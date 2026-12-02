
<?php

require_once __DIR__ . '/db.php';

// Получаем список мастеров
$mastersQuery = $pdo->query(
    'SELECT id, last_name, first_name, middle_name
     FROM masters
     ORDER BY last_name'
);

$masters = $mastersQuery->fetchAll();

// Получаем выбранный фильтр
$selectedMasterId = $_GET['master_id'] ?? '';

// Проверяем корректность выбранного мастера
$validMasterIds = array_map(
    'strval',
    array_column($masters, 'id')
);

if (
    $selectedMasterId !== ''
    && (
        !ctype_digit($selectedMasterId)
        || !in_array($selectedMasterId, $validMasterIds, true)
    )
) {
    $selectedMasterId = '';
}

// Формируем запрос оказанных услуг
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

if ($selectedMasterId !== '') {
    $sql .= ' WHERE m.id = :master_id';
}

$sql .= ' ORDER BY m.last_name, wi.completed_at';

$stmt = $pdo->prepare($sql);

if ($selectedMasterId !== '') {
    $stmt->bindValue(':master_id', (int)$selectedMasterId, PDO::PARAM_INT);
}

$stmt->execute();
$works = $stmt->fetchAll();

?>

<!DOCTYPE html>
<html lang="ru">
<head>
    <meta charset="UTF-8">
    <title>Оказанные услуги</title>

    <style>
        body {
            font-family: Arial, sans-serif;
            margin: 40px;
            background: #f4f4f4;
        }

        h1 {
            color: #333;
        }

        form {
            margin-bottom: 20px;
        }

        select, button {
            padding: 8px;
            font-size: 14px;
        }

        table {
            width: 100%;
            border-collapse: collapse;
            background: white;
        }

        th, td {
            border: 1px solid #ccc;
            padding: 10px;
            text-align: left;
        }

        th {
            background: #e5e5e5;
        }

        tr:nth-child(even) {
            background: #f9f9f9;
        }
    </style>
</head>

<body>

    <h1>Оказанные услуги</h1>

    <form method="GET" action="">
        <label for="master_id">Выберите мастера:</label>

        <select name="master_id" id="master_id">
            <option value="">Все мастера</option>

            <?php foreach ($masters as $master): ?>
                <option
                    value="<?= htmlspecialchars((string)$master['id']) ?>"
                    <?= $selectedMasterId === (string)$master['id'] ? 'selected' : '' ?>
                >
                    <?= htmlspecialchars(
                        $master['last_name'] . ' ' .
                        $master['first_name'] . ' ' .
                        ($master['middle_name'] ?? '')
                    ) ?>
                </option>
            <?php endforeach; ?>
        </select>

        <button type="submit">Показать</button>
    </form>

    <table>
        <thead>
            <tr>
                <th>№ мастера</th>
                <th>ФИО</th>
                <th>Дата работы</th>
                <th>Услуга</th>
                <th>Стоимость</th>
            </tr>
        </thead>

        <tbody>
            <?php if (empty($works)): ?>
                <tr>
                    <td colspan="5">Оказанных услуг не найдено.</td>
                </tr>
            <?php else: ?>

                <?php foreach ($works as $work): ?>
                    <tr>
                        <td><?= htmlspecialchars((string)$work['master_id']) ?></td>

                        <td><?= htmlspecialchars(
                            $work['last_name'] . ' ' .
                            $work['first_name'] . ' ' .
                            ($work['middle_name'] ?? '')
                        ) ?></td>

                        <td><?= htmlspecialchars($work['work_date']) ?></td>

                        <td><?= htmlspecialchars($work['service_name']) ?></td>

                        <td><?= number_format((float)$work['price'], 2, '.', '') ?></td>
                    </tr>
                <?php endforeach; ?>

            <?php endif; ?>
        </tbody>
    </table>

</body>
</html>

