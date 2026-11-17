<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/clock.php';

$samePoint = distance_in_meters(43.6532, -79.3832, 43.6532, -79.3832);
$oneDegreeLatitude = distance_in_meters(0, 0, 1, 0);
$sameNorthSouth = distance_in_meters(1, 0, 0, 0);

if ($samePoint !== 0.0) {
    throw new RuntimeException('Distance between identical points must be zero.');
}
if (abs($oneDegreeLatitude - 111195) > 1) {
    throw new RuntimeException('One degree of latitude produced an unexpected distance.');
}
if (abs($oneDegreeLatitude - $sameNorthSouth) > 0.001) {
    throw new RuntimeException('Distance must be symmetric.');
}

fwrite(STDOUT, "Geofence distance tests passed.\n");
