<?php
declare(strict_types=1);

function inventoryOptions(PDO $db,string $uid,array &$stock): array {
    $bays=runQuery($db,'SELECT b.id,b.code,l.name AS lab FROM bays b JOIN labs l ON l.id=b.lab_id
        JOIN lab_attendants a ON a.lab_id=l.id WHERE a.user_id=? ORDER BY l.name,b.code',[$uid])->fetchAll(PDO::FETCH_ASSOC);
    $categories=$db->query('SELECT id,name FROM categories ORDER BY name')->fetchAll(PDO::FETCH_ASSOC);
    $all=[];
    foreach(runQuery($db,'SELECT w.* FROM availability_windows w JOIN equipment e ON e.id=w.equipment_id
        JOIN bays b ON b.id=e.bay_id JOIN lab_attendants a ON a.lab_id=b.lab_id
        WHERE a.user_id=? ORDER BY w.weekday_iso,w.opens',[$uid]) as $w)
        $all[$w['equipment_id']][]=windowText($w);
    foreach($stock as &$r) $r['hours']=$all[$r['id']]??[];
    return compact('bays','categories');
}

function windowText(array $w): string {
    return $w['weekday_iso'].' '.substr($w['opens'],0,5).'-'.substr($w['closes'],0,5);
}

function validateHours(string $text, iterable $loans): array {
    $lines=explode(',',$text);
    if(count($lines)>48) throw new DomainException('Use at most 48 weekly windows.');
    sort($lines,SORT_STRING);
    $slots=[];
    foreach($lines as $line){
        if(!preg_match('/^([1-7]) ((?:[01]\d|2[0-3]):[0-5]\d)-((?:[01]\d|2[0-3]):[0-5]\d|24:00)$/D',$line,$m)
            || $m[2]>=$m[3]) throw new DomainException('Choose valid opening and closing times.');
        [, $day,$start,$end]=$m;
        if(isset($last[$day]) && $last[$day]>$start) throw new DomainException('Borrowing hours overlap on the same day.');
        $last[$day]=$end;
        $slots[]=[$day,$start,$end];
    }
    foreach($loans as $loan){
        $a=new DateTimeImmutable($loan['pickup_at'],new DateTimeZone('UTC'));
        $b=new DateTimeImmutable($loan['due_at'],new DateTimeZone('UTC'));
        $zone=new DateTimeZone('Asia/Beirut');
        $a=$a->setTimezone($zone); $b=$b->setTimezone($zone);
        foreach($slots as [$day,$start,$end]){
            if($day===$a->format('N') && $a->format('Ymd')===$b->format('Ymd') &&
               $start.':00'<=$a->format('H:i:s') && $end.':00'>=$b->format('H:i:s')) continue 2;
        }
        throw new DomainException('These hours exclude an active loan or scheduled reservation.');
    }
    return $slots;
}

function inventorySave(PDO $db,string $uid,string $action,array $in): string {
    $id=$in['id']??'';
    if(!preg_match('/^[1-9]\d{0,9}$/D',$id)) throw new DomainException('Select an item or bay.');
    $db->exec('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
    $db->beginTransaction();
    $add=$action==='add_item';
    $source=$add?'bays b':'equipment e JOIN bays b ON b.id=e.bay_id';
    $key=$add?'b.id':'e.id';
    if(!runQuery($db,"SELECT b.id FROM $source JOIN labs l ON l.id=b.lab_id
        JOIN lab_attendants a ON a.lab_id=l.id JOIN users u ON u.id=a.user_id
        WHERE $key=? AND u.id=? AND u.enabled=1 AND u.role_id=2 FOR UPDATE",[$id,$uid])->fetchColumn())
        throw new DomainException('Select a bay or item from your assigned labs.');
    if($add){
        $name=trim($in['name']??''); $spec=trim($in['spec']??'');
        $n=filter_var($in['stock']??'',FILTER_VALIDATE_INT);
        $cat=$in['category']??'';
        if(!$name || strlen($name)>120 || !$spec || strlen($spec)>800 || !$n || $n<1 || $n>2147483647 ||
           !preg_match('/^[1-9]\d{0,9}$/D',$cat) || !runQuery($db,'SELECT id FROM categories WHERE id=?',[$cat])->fetchColumn())
            throw new DomainException('Check name, specifications, category and positive stock.');
        if(runQuery($db,'SELECT id FROM equipment WHERE bay_id=? AND name=?',[$id,$name])->fetchColumn())
            throw new DomainException('This item already exists in that bay.');
        $slots=validateHours($in['hours']??'',[]);
        runQuery($db,"INSERT INTO equipment(bay_id,category_id,name,description,specifications,stock) VALUES(?,?,?,'',?,?)",[$id,$cat,$name,$spec,$n]);
        $id=$db->lastInsertId();
    }else{
        $old=runQuery($db,'SELECT * FROM availability_windows WHERE equipment_id=? ORDER BY weekday_iso,opens FOR UPDATE',[$id])->fetchAll(PDO::FETCH_ASSOC);
        foreach($old as $w) if(substr($w['opens'],-2)!=='00'||substr($w['closes'],-2)!=='00')
            throw new DomainException('This schedule uses seconds and requires manual review.');
        if(implode(',',array_map('windowText',$old))!==($in['previous']??null)) throw new DomainException('Hours changed. Refresh first.');
        $slots=validateHours($in['hours']??'',runQuery($db,"SELECT pickup_at,due_at FROM loans WHERE equipment_id=?
            AND (status='Active' OR (status='Upcoming' AND due_at>UTC_TIMESTAMP()))",[$id]));
        runQuery($db,'DELETE FROM availability_windows WHERE equipment_id=?',[$id]);
    }
    foreach($slots as [$day,$start,$end])
        runQuery($db,'INSERT INTO availability_windows(equipment_id,weekday_iso,opens,closes) VALUES(?,?,?,?)',[$id,$day,$start,$end]);
    $db->commit();
    return $add?'Equipment registered.':'Borrowing hours updated.';
}
