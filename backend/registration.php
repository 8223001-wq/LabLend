<?php
declare(strict_types=1);

function reply(int $status, string $message, array $extra=[]): never {
    http_response_code($status);
    echo json_encode(['message'=>$message]+$extra);
    exit;
}

function setting(string $key): string {
    $v = getenv($key);
    if (!$v) reply(503,'Gmail settings are missing.');
    return $v;
}

function googlePost(string $url, string $body, array $headers): array {
    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch,[CURLOPT_POST=>true,CURLOPT_POSTFIELDS=>$body,
            CURLOPT_HTTPHEADER=>$headers,CURLOPT_RETURNTRANSFER=>true,CURLOPT_TIMEOUT=>10]);
        $response = curl_exec($ch);
    } else {
        $context = stream_context_create(['http'=>['method'=>'POST','content'=>$body,
            'header'=>implode("\r\n",$headers),'timeout'=>10,'follow_location'=>0,'ignore_errors'=>true]]);
        $response = @file_get_contents($url,false,$context);
    }
    return json_decode((string)$response,true) ?: [];
}

function rawMail(string $email,string $code): string {
    $message = "From: LabLend <lablend.university@gmail.com>\r\nTo: $email\r\n".
        "Subject: Verify your LabLend email\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n".
        "Your LabLend registration code is $code. It expires in 10 minutes.\r\n".
        "Do not share this code. If you did not request it, ignore this email.";
    return rtrim(strtr(base64_encode($message),'+/','-_'),'=');
}

function deliver(string $email,string $code): void {
    $token = googlePost('https://oauth2.googleapis.com/token',http_build_query([
        'client_id'=>setting('GMAIL_CLIENT_ID'),'client_secret'=>setting('GMAIL_CLIENT_SECRET'),
        'refresh_token'=>setting('GMAIL_REFRESH_TOKEN'),'grant_type'=>'refresh_token'
    ]),['Content-Type: application/x-www-form-urlencoded']);
    if (empty($token['access_token'])) reply(502,($token['error']??'')==='invalid_grant'
        ? 'Gmail needs authorization again.' : 'Gmail connection failed.');
    $sent = googlePost('https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
        json_encode(['raw'=>rawMail($email,$code)]),
        ['Content-Type: application/json','Authorization: Bearer '.$token['access_token']]);
    if (empty($sent['id'])) reply(502,'Gmail could not confirm sending. Try again in a minute.');
}

function digest(string $value): string {
    return hash_hmac('sha256',$value,setting('GMAIL_REFRESH_TOKEN'));
}

function registration(PDO $db,string $action): never {
    if (strtolower(trim(explode(';',$_SERVER['CONTENT_TYPE']??'')[0]))!=='application/json')
        reply(415,'JSON required.');
    $data=json_decode(file_get_contents('php://input',false,null,0,4097),true);
    if (!is_array($data) || array_filter($data,fn($v)=>!is_string($v))) reply(400,'Invalid input.');
    $email=strtolower(trim($data['email']??''));
    if (strlen($email)>254 || !filter_var($email,FILTER_VALIDATE_EMAIL) || preg_match('/[\r\n]/',$email))
        reply(422,'Check your email address.');
    if ($action==='challenge') {
        $a=random_int(2,19);
        $b=random_int(2,19);
        $until=time()+120;
        reply(200,'Solve to request your code.', ['question'=>"$a + $b",'until'=>(string)$until,
            'proof'=>digest("challenge:$email:$until:".($a+$b))]);
    }
    if ($action==='send_code') {
        $until=$data['until']??'';
        $answer=trim($data['answer']??'');
        if ((int)$until<time() || !hash_equals(digest("challenge:$email:$until:$answer"),$data['proof']??''))
            reply(422,'Incorrect or expired challenge. Try again.');
        // Serialize rate checks and reservations, release before network I/O.
        if ((int)$db->query("SELECT GET_LOCK('lablend_send',2)")->fetchColumn()!==1)
            reply(429,'Please try again shortly.');
        try {
            $limit=$db->prepare("SELECT COUNT(*), COALESCE(MAX(email=? AND expires_at>UTC_TIMESTAMP()+INTERVAL 9 MINUTE),0)
                FROM email_verifications WHERE expires_at>UTC_TIMESTAMP()");
            $limit->execute([$email]);
            [$recent,$cooldown]=$limit->fetch(PDO::FETCH_NUM);
            if ($cooldown || $recent>=30) reply(429,'Please wait before requesting another code.');
            $code=sprintf('%06d',random_int(0,999999));
            $hash=digest("code:$email:$code");
            $db->prepare('INSERT INTO email_verifications(email,code_hash,expires_at)
                VALUES(?,?,UTC_TIMESTAMP()+INTERVAL 10 MINUTE)
                ON DUPLICATE KEY UPDATE code_hash=?, attempts=0, consumed_at=NULL,
                expires_at=UTC_TIMESTAMP()+INTERVAL 10 MINUTE')->execute([$email,$hash,$hash]);
        } finally {
            $db->query("SELECT RELEASE_LOCK('lablend_send')");
        }
        deliver($email,$code);
        reply(200,'Check your inbox and spam folder.');
    }
    $name=trim($data['name']??'');
    $id=trim($data['student_id']??'');
    $password=$data['password']??'';
    $code=$data['code']??'';
    if (!preg_match('/^.{2,120}$/uD',$name) || !preg_match('/^[A-Za-z0-9_-]{1,32}$/D',$id))
        reply(422,'Check your full name and student ID.');
    if (strlen($password)>72 || str_contains($password,"\0") || !preg_match('/^.{12,}$/us',$password))
        reply(422,'Use at least 12 password characters and at most 72 bytes.');
    if (!preg_match('/^[0-9]{6}$/D',$code)) reply(422,'Enter six digits.');
    $db->beginTransaction();
    $check=$db->prepare('SELECT code_hash FROM email_verifications WHERE email=? AND attempts<5
        AND consumed_at IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE');
    $check->execute([$email]);
    $hash=$check->fetchColumn();
    if (!$hash || !hash_equals($hash,digest("code:$email:$code"))) {
        if ($hash) $db->prepare('UPDATE email_verifications SET attempts=attempts+1 WHERE email=?')->execute([$email]);
        $db->commit();
        reply(422,'Incorrect or expired code. After five attempts request a new one.');
    }
    try {
        $db->prepare('INSERT INTO users(role_id,full_name,student_id,email,password_hash,verified_at)
            VALUES(1,?,?,?,?,UTC_TIMESTAMP())')->execute([$name,$id,$email,password_hash($password,PASSWORD_DEFAULT)]);
        $db->prepare('UPDATE email_verifications SET consumed_at=UTC_TIMESTAMP() WHERE email=?')->execute([$email]);
        $db->commit();
    } catch (PDOException $e) {
        $db->rollBack();
        if (($e->errorInfo[1]??0)==1062) reply(409,'Email or student ID already registered.');
        throw $e;
    }
    reply(201,'Student account created.');
}
