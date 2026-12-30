<?php
declare(strict_types=1);
require_once __DIR__."/inventory.php";

function staff(PDO $db,string $action,array $input,array $user): never {
    try {
        $uid=(string)$user['id'];
        if ($action==='session') {
            $data=staffView($db,$uid);
            reply(200,'Welcome',$data+['role'=>2,'name'=>$user['full_name'],'remaining'=>(int)$user['remaining']]);
        }
        $message=in_array($action,["hours","add_item"],true)?inventorySave($db,$uid,$action,$input):staffChange($db,$uid,$action,$input);
        reply(200,$message);
    } catch (DomainException $e) {
        if ($db->inTransaction()) $db->rollBack();
        reply(409,$e->getMessage());
    } catch (Throwable $e) {
        if ($db->inTransaction()) $db->rollBack();
        error_log('Staff operation failed: '.$e->getCode());
        reply(503,'Refresh the dashboard to check the latest status.');
    }
}

function staffView(PDO $db,string $uid): array {
    $labs=runQuery($db,'SELECT l.name FROM labs l JOIN lab_attendants a ON a.lab_id=l.id
        WHERE a.user_id=? ORDER BY l.name',[$uid])->fetchAll(PDO::FETCH_COLUMN);
    $scope=' JOIN bays b ON b.id=e.bay_id JOIN labs lab ON lab.id=b.lab_id
        JOIN lab_attendants a ON a.lab_id=lab.id WHERE a.user_id=? ';
    $stock=runQuery($db,"SELECT e.id,e.name,e.stock,b.code AS bay,lab.name AS lab FROM equipment e
        $scope ORDER BY lab.name,e.name",[$uid])->fetchAll(PDO::FETCH_ASSOC);
    $loans=runQuery($db,"SELECT l.id,l.quantity,l.status,l.pickup_at,l.due_at,u.full_name AS student,
        u.student_id,e.name,b.code AS bay,lab.name AS lab FROM loans l
        JOIN users u ON u.id=l.borrower_id JOIN equipment e ON e.id=l.equipment_id
        $scope AND l.status IN ('Upcoming','Active') ORDER BY l.due_at,l.pickup_at",[$uid])->fetchAll(PDO::FETCH_ASSOC);
    $now=gmdate('Y-m-d H:i:s');
    $today=substr(campusTime($now),0,10);
    foreach ($loans as &$r) {
        $r['local_start']=campusTime($r['pickup_at']);
        $r['local_end']=campusTime($r['due_at']);
        $r['today']=substr($r['local_start'],0,10)===$today;
        $r['late']=$r['due_at']<=$now;
        $r['ready']=$r['pickup_at']<=$now && !$r['late'];
    }
    unset($r);
    $options=inventoryOptions($db,$uid,$stock);
    return $options+compact('labs','stock','loans','today');
}

function staffChange(PDO $db,string $uid,string $action,array $input): string {
    $id=$input['id']??'';
    if (!preg_match('/^[1-9][0-9]{0,18}$/D',$id)) throw new DomainException('Invalid selection.');
    $db->exec('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
    $db->beginTransaction();
    $stock=$action==='stock';
    $source=$stock?'equipment e':'loans l JOIN equipment e ON e.id=l.equipment_id';
    $key=$stock?'e.id':'l.id';
    $extra=$stock?'':',l.status,l.quantity,l.pickup_at,l.due_at';
    $item=runQuery($db,"SELECT e.id,e.stock,b.id AS bay_id,lab.id AS lab_id,b.capacity AS bay_max,
        lab.capacity AS lab_max $extra FROM $source JOIN bays b ON b.id=e.bay_id
        JOIN labs lab ON lab.id=b.lab_id JOIN lab_attendants a ON a.lab_id=lab.id
        JOIN users u ON u.id=a.user_id WHERE $key=? AND a.user_id=? AND u.enabled=1 AND u.role_id=2 FOR UPDATE",
        [$id,$uid])->fetch(PDO::FETCH_ASSOC);
    if (!$item) throw new DomainException('This record is outside your assigned labs.');
    $now=gmdate('Y-m-d H:i:s');
    if ($stock) {
        $n=filter_var($input['stock']??'',FILTER_VALIDATE_INT);
        if ($n===false || $n<0 || $n>2147483647) throw new DomainException('Enter a valid whole number.');
        if ((string)$item['stock']!==($input['previous']??'')) throw new DomainException('Stock changed. Refresh first.');
        $events=[];
        $rows=runQuery($db,"SELECT pickup_at,due_at,quantity,status FROM loans WHERE equipment_id=?
            AND (status='Active' OR (status='Upcoming' AND due_at>?))",[$id,$now]);
        foreach ($rows as $row) {
            $start=max($now,$row['pickup_at']);
            $end=$row['due_at']>$now?$row['due_at']:'9999-12-31 23:59:59';
            $events[$start]=($events[$start]??0)+(int)$row['quantity'];
            $events[$end]=($events[$end]??0)-(int)$row['quantity'];
        }
        ksort($events);
        $used=0;
        foreach ($events as $change) {
            $used+=$change;
            if ($used>$n) throw new DomainException('Stock cannot fall below committed units.');
        }
        runQuery($db,'UPDATE equipment SET stock=? WHERE id=?',[$n,$id]);
        $message='Stock saved.';
    } elseif ($action==='pickup') {
        if ($item['status']!=='Upcoming' || $now<$item['pickup_at'] || $now>=$item['due_at'])
            throw new DomainException('Pickup is allowed only during the reserved time.');
        $active=runQuery($db,"SELECT l.equipment_id,l.quantity,e.bay_id FROM loans l
            JOIN equipment e ON e.id=l.equipment_id JOIN bays b ON b.id=e.bay_id
            WHERE b.lab_id=? AND l.status='Active'",[$item['lab_id']]);
        $left=(int)$item['stock']; $bay=(int)$item['bay_max']; $lab=(int)$item['lab_max'];
        foreach ($active as $r) {
            $lab-=$r['quantity'];
            if ($r['bay_id']==$item['bay_id']) $bay-=$r['quantity'];
            if ($r['equipment_id']==$item['id']) $left-=$r['quantity'];
        }
        if (min($left,$bay,$lab)<$item['quantity']) throw new DomainException('Waiting for equipment to be returned.');
        runQuery($db,"UPDATE loans SET status='Active',picked_up_at=? WHERE id=?",[$now,$id]);
        runQuery($db,"DELETE FROM notifications WHERE loan_id=? AND event_type='pickup' AND sent_at IS NULL",[$id]);
        $message='Pickup recorded.';
    } elseif ($action==='return' && $item['status']==='Active') {
        runQuery($db,"UPDATE loans SET status='Returned',returned_at=? WHERE id=?",[$now,$id]);
        runQuery($db,'DELETE FROM notifications WHERE loan_id=? AND sent_at IS NULL',[$id]);
        $message='Return recorded.';
    } else throw new DomainException('Loan status changed. Refresh first.');
    $db->commit();
    return $message;
}
