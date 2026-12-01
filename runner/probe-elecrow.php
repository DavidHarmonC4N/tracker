<?php
declare(strict_types=1);
// Temporary: reads every Elecrow seed listing with the real checker code and prints what it finds.
if (PHP_SAPI !== 'cli') { exit; }
define('OFFGRID_APP', true);
require __DIR__ . '/../includes/app.php';
require __DIR__ . '/../includes/scanner.php';
$seed = json_decode((string)file_get_contents(__DIR__ . '/../includes/seed.json'), true);
$cache = sys_get_temp_dir() . '/probe-' . bin2hex(random_bytes(4));
mkdir($cache, 0700);
foreach ($seed as $item) {
    if ($item['seller'] !== 'Elecrow') { continue; }
    $started = microtime(true);
    try {
        $found = scan_item($item, $cache);
        echo $item['id'] . ' -> ' . $found['status'] . ' ' . ($found['price'] === null ? 'no price' : '$' . number_format($found['price'] / 100, 2)) . ' (' . $found['detail'] . ') ' . round(microtime(true) - $started, 1) . "s\n";
    } catch (Throwable $e) {
        echo $item['id'] . ' -> FAILED: ' . $e->getMessage() . "\n";
    }
}
