<?php
declare(strict_types=1);

function dueNotifications(PDO $db): array {
    return $db->query("SELECT n.loan_id,n.recipient_id,n.event_type,u.email,u.role_id,
        l.pickup_at,l.due_at,l.quantity,l.status,e.name,b.code,lab.name AS lab
        FROM notifications n JOIN users u ON u.id=n.recipient_id
        JOIN loans l ON l.id=n.loan_id JOIN equipment e ON e.id=l.equipment_id
        JOIN bays b ON b.id=e.bay_id JOIN labs lab ON lab.id=b.lab_id
        WHERE n.sent_at IS NULL AND n.send_at<=UTC_TIMESTAMP()
        AND u.enabled=1 AND u.verified_at IS NOT NULL
        AND ((u.role_id=1 AND u.id=l.borrower_id) OR (u.role_id=2 AND EXISTS
          (SELECT 1 FROM lab_attendants a WHERE a.user_id=u.id AND a.lab_id=lab.id)))
        AND ((n.event_type='pickup' AND l.status='Upcoming' AND l.pickup_at>UTC_TIMESTAMP())
          OR (n.event_type='return' AND l.status IN ('Upcoming','Active') AND l.due_at>UTC_TIMESTAMP()))
        ORDER BY n.send_at,n.loan_id,n.recipient_id LIMIT 20")->fetchAll(PDO::FETCH_ASSOC);
}

function reminderMail(array $r): string {
    $pickup=$r['event_type']==='pickup';
    $staff=(int)$r['role_id']===2;
    $event=$pickup?'pickup':'return';
    $when=campusTime($r[$pickup?'pickup_at':'due_at']);
    $text=$staff?"A $event is scheduled in your lab.": "Your equipment $event is scheduled.";
    $body="$text\r\n\r\nLoan #{$r['loan_id']} | {$r['name']} x {$r['quantity']}\r\n".
        "{$r['lab']} | Bay {$r['code']}\r\n".ucfirst($event)." time: $when (Beirut)\r\n";
    if(!$pickup && $r['status']==='Upcoming') $body.="This return time applies if the equipment is collected.\r\n";
    $message="From: LabLend <lablend.university@gmail.com>\r\nTo: {$r['email']}\r\n".
        "Subject: LabLend $event reminder - loan #{$r['loan_id']}\r\nMIME-Version: 1.0\r\n".
        "Content-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n".chunk_split(base64_encode($body));
    return rtrim(strtr(base64_encode($message),'+/','-_'),'=');
}

function sendBatch(PDO $db,array $rows,callable $send): array {
    $sent=$failed=0;
    $started=microtime(true);
    foreach($rows as $r){
        if(microtime(true)-$started>15) break;
        $args=[$r['loan_id'],$r['recipient_id'],$r['event_type']];
        if(!runQuery($db,'SELECT 1 FROM notifications WHERE loan_id=? AND recipient_id=? AND event_type=? AND sent_at IS NULL',$args)->fetchColumn()) continue;
        if(!filter_var($r['email'],FILTER_VALIDATE_EMAIL) || !$send(reminderMail($r))){
            $failed++;
            continue;
        }
        runQuery($db,'UPDATE notifications SET sent_at=UTC_TIMESTAMP() WHERE loan_id=? AND recipient_id=? AND event_type=? AND sent_at IS NULL',$args);
        $sent++;
    }
    return compact('sent','failed');
}

function dispatchReminders(PDO $db): never {
    if((int)$db->query("SELECT GET_LOCK('lablend_reminders',0)")->fetchColumn()!==1) reply(409,'Worker busy.');
    try {
        $rows=dueNotifications($db);
        $result=['sent'=>0,'failed'=>0];
        if($rows){
            $token=googlePost('https://oauth2.googleapis.com/token',http_build_query([
                'client_id'=>setting('GMAIL_CLIENT_ID'),'client_secret'=>setting('GMAIL_CLIENT_SECRET'),
                'refresh_token'=>setting('GMAIL_REFRESH_TOKEN'),'grant_type'=>'refresh_token'
            ]),['Content-Type: application/x-www-form-urlencoded']);
            if(empty($token['access_token'])) throw new RuntimeException('Gmail unavailable');
            $result=sendBatch($db,$rows,static function($raw)use($token){
                $response=googlePost('https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
                    json_encode(['raw'=>$raw]),['Content-Type: application/json','Authorization: Bearer '.$token['access_token']]);
                return !empty($response['id']);
            });
        }
    } finally {
        $db->query("SELECT RELEASE_LOCK('lablend_reminders')");
    }
    reply($result['failed']?502:200,'Reminder check complete.',$result);
}
