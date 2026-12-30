<?php
declare(strict_types=1);

require_once __DIR__ . '/registration.php';
require_once __DIR__ . '/auth.php';
require_once __DIR__ . '/booking.php';
require_once __DIR__ . '/staff.php';
ini_set('display_errors', '0');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function respond(int $code, string $status): void
{
    http_response_code($code);
    echo json_encode(['service' => 'LabLend', 'database' => $status]);
    exit;
}

$reminders=($_GET['action']??'')==='reminders';
if ($reminders) {
    $secret=(string)getenv('REMINDER_SECRET');
    if(strlen($secret)<32 || !hash_equals($secret,$_SERVER['HTTP_X_LABLEND_KEY']??'')) reply(403,'Access denied.');
}
$registration = $reminders || in_array($_GET['action'] ?? '', ['challenge','send_code','register','login','session','logout','availability','reserve','cancel','pickup','return','stock','add_item','hours'] , true);
if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== ($registration ? 'POST' : 'GET')) {
    header($registration ? 'Allow: POST' : 'Allow: GET');
    respond(405, 'not_checked');
}

$config = [];
foreach (['DB_HOST', 'DB_NAME', 'DB_USERNAME', 'DB_PASSWORD', 'DB_PORT'] as $key) {
    $value = getenv($key);
    if ($value === false || $value === '') {
        respond(503, 'configuration_missing');
    }
    $config[$key] = $value;
}

try {
    $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4',
        $config['DB_HOST'], (int) $config['DB_PORT'], $config['DB_NAME']);
    $db = new PDO($dsn, $config['DB_USERNAME'], $config['DB_PASSWORD'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_EMULATE_PREPARES => false
    ]);
    if ($reminders) { require __DIR__."/reminders.php"; dispatchReminders($db); }
    if (in_array($_GET['action'] ?? '', ['login','session','logout','availability','reserve','cancel','pickup','return','stock','add_item','hours'] , true)) auth($db, $_GET['action']);
    if ($registration) registration($db, $_GET['action']);
    if (($_GET['action'] ?? '') === 'catalog') {
        $sql = 'SELECT e.id, e.name, e.stock, e.description, e.specifications,
                       b.code AS bay, l.name AS lab, c.name AS category,
                       w.weekday_iso, w.opens, w.closes
                FROM equipment e
                JOIN bays b ON b.id = e.bay_id
                JOIN labs l ON l.id = b.lab_id
                JOIN categories c ON c.id = e.category_id
                LEFT JOIN availability_windows w ON w.equipment_id = e.id
                ORDER BY l.name, e.name, e.id, w.weekday_iso, w.opens';
        $items = [];
        foreach ($db->query($sql, PDO::FETCH_ASSOC) as $row) {
            $id = $row['id'];
            if (!isset($items[$id])) {
                $items[$id] = array_slice($row, 0, 8, true);
                $items[$id]['windows'] = [];
            }
            if ($row['weekday_iso'] !== null) {
                $items[$id]['windows'][] = array_slice($row, 8, null, true);
            }
        }
        echo json_encode(['items' => array_values($items)], JSON_THROW_ON_ERROR);
        exit;
    }
    if ((int) $db->query('SELECT 1')->fetchColumn() === 1) {
        respond(200, 'connected');
    }
} catch (Throwable $error) {
    error_log('LabLend database check failed: ' . $error->getCode());
}
respond(503, 'unavailable');
