<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/clock.php';

$locations = [
    [
        'id' => 1,
        'name' => 'North',
        'latitude' => 43.6532,
        'longitude' => -79.3832,
        'radius_meters' => 150,
        'max_accuracy_meters' => 50,
    ],
    [
        'id' => 2,
        'name' => 'South',
        'latitude' => 43.6533,
        'longitude' => -79.3832,
        'radius_meters' => 150,
        'max_accuracy_meters' => 50,
    ],
];

$match = select_employee_location($locations, [
    'latitude' => 43.6532,
    'longitude' => -79.3832,
    'accuracy_meters' => 5.0,
]);
if ($match['id'] !== 1 || $match['name'] !== 'North') {
    throw new RuntimeException('Overlapping geofences should choose the nearest location.');
}

$outside = false;
try {
    select_employee_location($locations, [
        'latitude' => 43.66,
        'longitude' => -79.3832,
        'accuracy_meters' => 5.0,
    ]);
} catch (ApiException $error) {
    $outside = $error->errorCode === 'outside_geofence';
}
if (!$outside) {
    throw new RuntimeException('Coordinates outside assigned geofences must be rejected.');
}

$inaccurate = false;
try {
    select_employee_location($locations, [
        'latitude' => 43.6532,
        'longitude' => -79.3832,
        'accuracy_meters' => 60.0,
    ]);
} catch (ApiException $error) {
    $inaccurate = $error->errorCode === 'location_accuracy_too_low';
}
if (!$inaccurate) {
    throw new RuntimeException('Low-accuracy coordinates must be rejected.');
}

fwrite(STDOUT, "Employee location matching tests passed.\n");
