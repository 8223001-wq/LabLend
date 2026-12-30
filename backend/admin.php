<?php
declare(strict_types=1);

// Called only for a verified administrator session.
function campusDirectory(PDO $db): array {
    $staff=[];
    $rows=$db->query('SELECT u.id,u.full_name,u.enabled,l.name AS lab
        FROM users u LEFT JOIN lab_attendants a ON a.user_id=u.id
        LEFT JOIN labs l ON l.id=a.lab_id WHERE u.role_id=2 ORDER BY u.full_name,u.id,l.name');
    foreach($rows as $r){
        $id=$r['id'];
        $staff[$id]??=['name'=>$r['full_name'],'enabled'=>(bool)$r['enabled'],'labs'=>[]];
        if($r['lab']!==null) $staff[$id]['labs'][]=$r['lab'];
    }
    $items=[];
    $rows=$db->query('SELECT e.id,e.name,e.stock,c.name AS category,b.code AS bay,l.name AS lab,
        w.weekday_iso,w.opens,w.closes FROM equipment e JOIN categories c ON c.id=e.category_id
        JOIN bays b ON b.id=e.bay_id JOIN labs l ON l.id=b.lab_id
        LEFT JOIN availability_windows w ON w.equipment_id=e.id
        ORDER BY l.name,b.code,e.name,e.id,w.weekday_iso,w.opens');
    foreach($rows as $r){
        $id=$r['id'];
        $items[$id]??=['name'=>$r['name'],'stock'=>(int)$r['stock'],'category'=>$r['category'],
            'lab'=>$r['lab'],'bay'=>$r['bay'],'hours'=>[]];
        if($r['weekday_iso']!==null){
            $day=['','Mon','Tue','Wed','Thu','Fri','Sat','Sun'][(int)$r['weekday_iso']];
            $items[$id]['hours'][]=$day.'  '.substr($r['opens'],0,5).' – '.substr($r['closes'],0,5);
        }
    }
    return ['attendants'=>array_values($staff),'equipment'=>array_values($items)];
}

function adminLedger(PDO $db): array {
    $now=gmdate('Y-m-d H:i:s');
    $rows=$db->query('SELECT l.id,l.quantity,l.status,l.pickup_at,l.due_at,l.picked_up_at,l.returned_at,
        u.full_name AS student,u.student_id,e.name,c.name AS category,b.code AS bay,lab.name AS lab
        FROM loans l JOIN users u ON u.id=l.borrower_id JOIN equipment e ON e.id=l.equipment_id
        JOIN categories c ON c.id=e.category_id JOIN bays b ON b.id=e.bay_id JOIN labs lab ON lab.id=b.lab_id
        ORDER BY l.pickup_at DESC,l.id DESC');
    $ledger=[];
    while($r=$rows->fetch(PDO::FETCH_ASSOC)){
        if($r['due_at']<=$now){
            if($r['status']==='Upcoming' && !$r['picked_up_at']) $r['status']='Missed';
            if($r['status']==='Active' && !$r['returned_at']) $r['status']='Overdue';
        }
        foreach(['pickup_at'=>'local_start','due_at'=>'local_end','picked_up_at'=>'collected','returned_at'=>'returned'] as $key=>$label){
            $r[$label]=$r[$key] ? campusTime($r[$key]) : null;
            unset($r[$key]);
        }
        $ledger[]=$r;
    }
    return $ledger;
}
