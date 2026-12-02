
<?php

require_once __DIR__ . '/db.php';

// Получаем всех мастеров из базы данных
$mastersQuery = $pdo->query(
    'SELECT id, last_name, first_name, middle_name
     FROM masters
     ORDER BY last_name'
);

$masters = $mastersQuery->fetchAll();

if (empty($masters)) {
    exit("В базе данных нет мастеров.\n");
}

// Выводим список мастеров
echo "СПИСОК МАСТЕРОВ:\n";

foreach ($masters as $master) {
    $fullName = $master['last_name'] . ' '
        . $master['first_name'] . ' '
        . ($master['middle_name'] ?? '');

    echo $master['id'] . " — " . trim($fullName) . "\n";
}

// Запрашиваем номер мастера
echo "\nВведите номер мастера или нажмите Enter для вывода всех: ";
$input = trim(fgets(STDIN));

$masterId = null;

if ($input !== '') {
    if (!ctype_digit($input)) {
        exit("Ошибка: необходимо ввести целое положительное число.\n");
    }

    $masterId = (int)$input;

    $masterIds = array_column($masters, 'id');

    if (!in_array($masterId, $masterIds)) {
        exit("Ошибка: мастера с таким номером нет в базе данных.\n");
    }
}

// Получаем оказанные услуги
$sql = '
    SELECT
        m.id AS master_id,
        m.last_name,
        m.first_name,
        m.middle_name,
        wi.completed_at AS work_date,
        s.name AS service_name,
        wi.price
    FROM work_order_items wi
    JOIN masters m ON wi.master_id = m.id
    JOIN services s ON wi.service_id = s.id
    JOIN work_orders wo ON wi.work_order_id = wo.id
';

if ($masterId !== null) {
    $sql .= ' WHERE m.id = :master_id';
}

$sql .= ' ORDER BY m.last_name, wi.completed_at';

$stmt = $pdo->prepare($sql);

if ($masterId !== null) {
    $stmt->bindValue(':master_id', $masterId, PDO::PARAM_INT);
}

$stmt->execute();

$works = $stmt->fetchAll();

// Функция для выравнивания текста в таблице
function padRight(string $value, int $width): string
{
    $length = iconv_strlen($value, 'UTF-8');
    return $value . str_repeat(' ', max(0, $width - $length));
}

// Вывод таблицы
$headers = [
    '№ мастера',
    'ФИО',
    'Дата работы',
    'Услуга',
    'Стоимость'
];

$widths = [10, 30, 20, 25, 12];

$separator = '+';
foreach ($widths as $width) {
    $separator .= str_repeat('-', $width + 2) . '+';
}

echo "\nОКАЗАННЫЕ УСЛУГИ:\n";
echo $separator . "\n";

echo '|';
foreach ($headers as $index => $header) {
    echo ' ' . padRight($header, $widths[$index]) . ' |';
}
echo "\n";

echo $separator . "\n";

if (empty($works)) {
    echo "Оказанных услуг не найдено.\n";
} else {
    foreach ($works as $work) {
        $fullName = trim(
            $work['last_name'] . ' ' .
            $work['first_name'] . ' ' .
            ($work['middle_name'] ?? '')
        );

        $row = [
            (string)$work['master_id'],
            $fullName,
            $work['work_date'],
            $work['service_name'],
            number_format((float)$work['price'], 2, '.', '') 
        ];

        echo '|';
        foreach ($row as $index => $value) {
            echo ' ' . padRight($value, $widths[$index]) . ' |';
        }
        echo "\n";
    }
}

echo $separator . "\n";
