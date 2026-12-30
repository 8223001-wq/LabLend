<?php
declare(strict_types=1);

function campusTime(string $utc): string {
    return (new DateTimeImmutable($utc,new DateTimeZone('UTC')))
        ->setTimezone(new DateTimeZone('Asia/Beirut'))->format('Y-m-d H:i');
}

function slot(string $text): DateTimeImmutable {
    $date=DateTimeImmutable::createFromFormat('!Y-m-d H:i',$text,new DateTimeZone('Asia/Beirut'));
    if (!$date || $date->format('Y-m-d H:i')!==$text) throw new DomainException('Invalid campus time.');
    return $date;
}

// Group simultaneous starts and returns before calculating peak usage.
function available(array $item,array $loans,string $start): int {
    $events=[];
    foreach ($loans as $loan) {
        if ($loan['lab_id']!=$item['lab_id']) continue;
        $units=(int)$loan['quantity'];
        $delta=[$units,$loan['bay_id']==$item['bay_id']?$units:0,
            $loan['equipment_id']==$item['id']?$units:0];
        foreach ([max($start,$loan['pickup_at'])=>1,$loan['due_at']=>-1] as $t=>$sign) {
            foreach ($delta as $k=>$n) $events[$t][$k]=($events[$t][$k]??0)+$sign*$n;
        }
    }
    ksort($events);
    $limits=[(int)$item['lab_max'],(int)$item['bay_max'],(int)$item['stock']];
    $free=min($limits);
    foreach ($events as $delta) {
        foreach ($delta as $k=>$n) $limits[$k]-=$n;
        $free=min($free,min($limits));
    }
    return max(0,$free);
}

function runQuery(PDO $db,string $sql,array $args=[]): PDOStatement {
    $q=$db->prepare($sql);
    $q->execute($args);
    return $q;
}

function booking(PDO $db,string $action,array $input,string $uid): never {
    try {
        $result=processBooking($db,$action,$input,$uid);
        reply(200,$result['message'],$result);
    } catch (DomainException $e) {
        if ($db->inTransaction()) $db->rollBack();
        reply(409,$e->getMessage());
    } catch (Throwable $e) {
        if ($db->inTransaction()) $db->rollBack();
        error_log('Booking failure '. $e->getCode());
        reply(503,'Could not complete request. Refresh My loans before retrying.');
    }
}

function processBooking(PDO $db,string $action,array $input,string $uid): array {
    $id=$input['id']??'';
    if ($action!=='availability') {
        if (!preg_match('/^[1-9][0-9]{0,18}$/D',$id)) throw new DomainException('Invalid selection.');
        $db->exec('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
        $db->beginTransaction();
        if (!runQuery($db,'SELECT id FROM users WHERE id=? AND role_id=1 AND enabled=1 FOR UPDATE',[$uid])->fetchColumn())
            throw new DomainException('Student access required.');
    }
    if ($action==='cancel') {
        $q=runQuery($db,"UPDATE loans SET status='Cancelled' WHERE id=? AND borrower_id=?
            AND status='Upcoming' AND pickup_at>UTC_TIMESTAMP()",[$id,$uid]);
        if ($q->rowCount()!==1) throw new DomainException('This reservation cannot be cancelled.');
        runQuery($db,'DELETE FROM notifications WHERE loan_id=? AND sent_at IS NULL',[$id]);
        $db->commit();
        return ['message'=>'Reservation cancelled.'];
    }
    $a=slot($input['start']??'');
    $b=slot($input['end']??'');
    if ($a>=$b || $a->format('Ymd')!==$b->format('Ymd'))
        throw new DomainException('Choose a later return on the same day.');
    $start=$a->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
    $end=$b->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
    $reserve=$action==='reserve';
    if ($reserve) {
        // Serialize bookings sharing a lab, even across different equipment.
        $lab=runQuery($db,'SELECT l.id FROM labs l JOIN bays b ON l.id=b.lab_id
            JOIN equipment e ON e.bay_id=b.id WHERE e.id=? FOR UPDATE',[$id])->fetchColumn();
        if (!$lab) throw new DomainException('Equipment unavailable.');
    }
    if ($start<=gmdate('Y-m-d H:i:s')) throw new DomainException('Choose a future pickup.');
    $loans=runQuery($db,"SELECT l.borrower_id,l.equipment_id,l.quantity,l.pickup_at,CASE WHEN l.status='Active' AND l.due_at<=UTC_TIMESTAMP() THEN '9999-12-31 23:59:59' ELSE l.due_at END AS due_at,e.bay_id,b.lab_id
        FROM loans l JOIN equipment e ON e.id=l.equipment_id JOIN bays b ON b.id=e.bay_id
        WHERE l.status IN ('Upcoming','Active') AND l.pickup_at<? AND (l.due_at>? OR (l.status='Active' AND l.due_at<=UTC_TIMESTAMP()))",[$end,$start])->fetchAll(PDO::FETCH_ASSOC);
    foreach ($loans as $loan) {
        if ((string)$loan['borrower_id']===$uid) throw new DomainException('You already have a loan during this time.');
    }
    $items=runQuery($db,'SELECT e.id,e.stock,e.bay_id,b.lab_id,b.capacity AS bay_max,l.capacity AS lab_max,
        EXISTS(SELECT 1 FROM availability_windows w WHERE w.equipment_id=e.id
          AND w.weekday_iso=? AND w.opens<=? AND w.closes>=?) AS is_open
        FROM equipment e JOIN bays b ON b.id=e.bay_id JOIN labs l ON l.id=b.lab_id',
        [$a->format('N'),$a->format('H:i:s'),$b->format('H:i:s')])->fetchAll(PDO::FETCH_ASSOC);
    $free=[];
    foreach ($items as $item) $free[$item['id']]=$item['is_open']?available($item,$loans,$start):-1;
    if (!$reserve) return ['message'=>'Availability checked.','free'=>(object)$free];
    $n=filter_var($input['quantity']??'',FILTER_VALIDATE_INT);
    if (!$n || $n<1 || $n>($free[$id]??0)) throw new DomainException('Availability changed. Check the time and quantity again.');
    runQuery($db,'INSERT INTO loans(borrower_id,equipment_id,quantity,pickup_at,due_at) VALUES(?,?,?,?,?)',
        [$uid,$id,$n,$start,$end]);
    $loanId=$db->lastInsertId();
    $recipients=runQuery($db,'SELECT user_id FROM lab_attendants WHERE lab_id=?',[$lab])->fetchAll(PDO::FETCH_COLUMN);
    $recipients[]=$uid;
    foreach (array_unique($recipients) as $recipient) {
        foreach (['pickup'=>$a,'return'=>$b] as $type=>$when) {
            runQuery($db,'INSERT INTO notifications(loan_id,recipient_id,event_type,send_at) VALUES(?,?,?,?)',
                [$loanId,$recipient,$type,$when->setTimezone(new DateTimeZone('UTC'))->modify('-1 hour')->format('Y-m-d H:i:s')]);
        }
    }
    $db->commit();
    return ['message'=>'Reservation confirmed.'];
}
