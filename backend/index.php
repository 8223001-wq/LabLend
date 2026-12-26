<?php
declare(strict_types=1);

// Read-only connectivity check. Never return credentials or exception details.
ini_set('display_errors', '0');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function respond(int $code, string $status): void
{
    http_response_code($code);
    echo json_encode(['service' => 'LabLend', 'database' => $status]);
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'GET') {
    header('Allow: GET');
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
    if ((int) $db->query('SELECT 1')->fetchColumn() === 1) {
        respond(200, 'connected');
    }
} catch (Throwable $error) {
    error_log('LabLend database check failed: ' . $error->getCode());
}
respond(503, 'unavailable');
