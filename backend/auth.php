<?php
declare(strict_types=1);

require_once __DIR__."/admin.php";
function auth(PDO $db,string $action): never {
    $input=json_decode(file_get_contents('php://input',false,null,0,4097),true);
    if (!is_array($input) || array_filter($input,fn($v)=>!is_string($v))) reply(400,'Invalid input.');
    if ($action==='login') {
        $email=strtolower(trim($input['email']??''));
        $password=$input['password']??'';
        $until=$input['until']??'';
        $answer=trim($input['answer']??'');
        if (!filter_var($email,FILTER_VALIDATE_EMAIL) || strlen($password)>72 || !$password)
            reply(422,'Check your email and password.');
        if ((int)$until<time() || !hash_equals(digest("challenge:$email:$until:$answer"),$input['proof']??''))
            reply(422,'Incorrect or expired challenge. Try again.');
        $key=hash('sha256',$email);
        $db->prepare('INSERT INTO login_limits(email_key,tries,until_at)
            VALUES(?,1,UTC_TIMESTAMP()+INTERVAL 10 MINUTE)
            ON DUPLICATE KEY UPDATE tries=IF(until_at<=UTC_TIMESTAMP(),1,tries+1),
            until_at=IF(until_at<=UTC_TIMESTAMP(),UTC_TIMESTAMP()+INTERVAL 10 MINUTE,until_at)')
            ->execute([$key]);
        $limit=$db->prepare('SELECT tries FROM login_limits WHERE email_key=?');
        $limit->execute([$key]);
        if ((int)$limit->fetchColumn()>8) reply(429,'Too many attempts. Wait 10 minutes.');
        $q=$db->prepare('SELECT id,password_hash FROM users WHERE email=? AND enabled=1 AND verified_at IS NOT NULL');
        $q->execute([$email]);
        $user=$q->fetch(PDO::FETCH_ASSOC);
        $fallback='$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.';
        if (!password_verify($password,$user['password_hash']??$fallback) || !$user)
            reply(401,'Check your email and LabLend password.');
        $db->prepare('DELETE FROM login_limits WHERE email_key=? OR until_at<=UTC_TIMESTAMP()')->execute([$key]);
        $token=bin2hex(random_bytes(32));
        $db->prepare('INSERT INTO sessions(token_hash,user_id,issued_at,expires_at)
            VALUES(UNHEX(?),?,UTC_TIMESTAMP(),UTC_TIMESTAMP()+INTERVAL 24 HOUR)')
            ->execute([hash('sha256',$token),$user['id']]);
        reply(200,'Signed in.',['token'=>$token]);
    }
    $hash=hash('sha256',$input['token']??'');
    if ($action==='logout') {
        $db->prepare('UPDATE sessions SET revoked_at=UTC_TIMESTAMP() WHERE token_hash=UNHEX(?) AND revoked_at IS NULL')
            ->execute([$hash]);
        reply(200,'Signed out.');
    }
    $q=$db->prepare('SELECT u.id,u.full_name,u.role_id,TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),s.expires_at) AS remaining
        FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token_hash=UNHEX(?) AND s.revoked_at IS NULL
        AND s.expires_at>UTC_TIMESTAMP() AND u.enabled=1 AND u.verified_at IS NOT NULL');
    $q->execute([$hash]);
    $u=$q->fetch(PDO::FETCH_ASSOC);
    if (!$u) reply(401,'Please sign in again.');
    $role=(int)$u['role_id'];
    if ($role===1 && $action==="session") reply(200,"Welcome",["name"=>$u["full_name"],"role"=>1,"remaining"=>(int)$u["remaining"]]+studentLoans($db,(string)$u["id"]));
    if ($role===2 && in_array($action,["session","pickup","return","stock","add_item","hours"],true)) staff($db,$action,$input,$u);
    if (in_array($action,["pickup","return","stock","add_item","hours"],true)) reply(403,"Lab attendant account required.");
    if ($action!=='session') {
        if ($role!==1) reply(403,'Student account required.');
        booking($db,$action,$input,(string)$u['id']);
    }
    if ($role!==3) reply(403,'Unknown role.');
    $ledger=adminLedger($db);
    $current=array_values(array_filter($ledger,fn($r)=>in_array($r['status'],['Active','Upcoming','Overdue'],true)));
    reply(200,'Welcome',['name'=>$u['full_name'],'role'=>3,'remaining'=>(int)$u['remaining'],
        'loans'=>$current,'ledger'=>$ledger]+campusDirectory($db));
}

function studentLoans(PDO $db,string $uid): array {
    $rows=$db->prepare("SELECT l.id,l.quantity,l.status,l.pickup_at,l.due_at,l.picked_up_at,l.returned_at,
        e.name,b.code AS bay,lab.name AS lab FROM loans l
        JOIN equipment e ON e.id=l.equipment_id JOIN bays b ON b.id=e.bay_id
        JOIN labs lab ON lab.id=b.lab_id WHERE l.borrower_id=? ORDER BY l.pickup_at,l.id");
    $rows->execute([$uid]);
    $now=gmdate('Y-m-d H:i:s');
    $current=$past=[];
    foreach ($rows->fetchAll(PDO::FETCH_ASSOC) as $r) {
        if ($r['status']==='Upcoming' && $r['due_at']<=$now) $r['status']='Missed';
        $r['can_cancel']=$r['status']==='Upcoming' && $r['pickup_at']>$now;
        $r['late']=$r['status']==='Active' && $r['due_at']<=$now;
        foreach (['pickup_at'=>'local_start','due_at'=>'local_end','picked_up_at'=>'collected','returned_at'=>'returned'] as $key=>$label)
            $r[$label]=$r[$key] ? campusTime($r[$key]) : null;
        if (in_array($r['status'],['Upcoming','Active'],true)) $current[]=$r;
        else $past[]=$r;
    }
    return ['loans'=>$current,'history'=>array_reverse($past)];
}
