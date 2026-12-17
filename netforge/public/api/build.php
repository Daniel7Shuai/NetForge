<?php
declare(strict_types=1);
require __DIR__ . '/../../src/bootstrap.php';

use NetForge\Api;
use NetForge\GameError;
use NetForge\GameState;
use NetForge\Progress\Income;
use NetForge\Rules;
use NetForge\Servers;

// The server workshop. POST {action, build?, ...} -> {message?, build, objectiveDone, state}
//   start {item}                  an empty chassis onto the workbench
//   fit {build, item, slot?}      take {build, kind, slot}
//   bench {build, on}             onto the workbench, or off it
//   scrap {build}                 back into parts
//   rename {build, name}
//   os {build, os}                host {build, app}
//   rack {build, x, y, u}         into a rack
$uid = Api::begin('POST');
Api::run(function () use ($uid): void {
    $in = Api::body();
    $int = fn (string $k) => is_int($in[$k] ?? null) ? $in[$k] : null;
    $str = fn (string $k) => is_string($in[$k] ?? null) ? $in[$k] : '';
    $build = (int) $int('build');
    Income::accrue($uid); // pay out at the old rate before anything changes
    $message = null;
    switch ($in['action'] ?? '') {
        case 'start':
            $build = Servers::start($uid, $str('item'));
            break;
        case 'fit':
            $message = Servers::fit($uid, $build, $str('item'), $int('slot'));
            break;
        case 'take':
            $message = Servers::take($uid, $build, $str('kind'), (int) $int('slot'));
            break;
        case 'bench':
            Servers::bench($uid, $build, (bool) ($in['on'] ?? true));
            break;
        case 'scrap':
            $message = Servers::scrap($uid, $build);
            break;
        case 'rename':
            Servers::rename($uid, $build, $str('name'));
            break;
        case 'os':
            $message = Servers::installOs($uid, $build, $str('os'));
            break;
        case 'host':
            $message = Servers::host($uid, $build, $str('app'));
            break;
        case 'rack':
            if ($int('x') === null || $int('y') === null) {
                throw new GameError('Pick a rack.');
            }
            Servers::rack($uid, $build, $int('x'), $int('y'), $int('u'));
            break;
        default:
            throw new GameError('Unknown workshop action.');
    }
    $done = Rules::checkObjective($uid);
    Api::ok(['message' => $message, 'build' => $build, 'objectiveDone' => $done !== null, 'state' => GameState::load($uid)]);
});
