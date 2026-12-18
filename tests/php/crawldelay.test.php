<?php
declare(strict_types=1);
// A seller's robots.txt can ask for a pause between requests. The checker honours it, up to a minute.
require dirname(__DIR__) . '/lib/harness.php';
$site = load_site();

$elecrow = "User-agent: *\nDisallow: /checkout/\nCrawl-delay: 30\n\nUser-agent: ChatGPT-User\nDisallow: /download/\n";
check('a crawl delay for everyone is read', robots_crawl_delay($elecrow) === 30);
check('no crawl delay is no pause', robots_crawl_delay("User-agent: *\nDisallow: /cart\n") === 0 && robots_crawl_delay('') === 0);
check('a delay for another robot does not apply to us', robots_crawl_delay("User-agent: SomeBot\nCrawl-delay: 20\n\nUser-agent: *\nDisallow: /x\n") === 0);
check('a delay named for this checker wins over the general one', robots_crawl_delay("User-agent: *\nCrawl-delay: 30\n\nUser-agent: OffgridCommsTracker\nCrawl-delay: 5\n") === 5);
check('a fractional delay rounds up, and a silly one is capped at a minute', robots_crawl_delay("User-agent: *\nCrawl-delay: 2.5\n") === 3 && robots_crawl_delay("User-agent: *\nCrawl-delay: 3600\n") === 60);
check('junk values and comments are ignored', robots_crawl_delay("User-agent: *\nCrawl-delay: soon # later\n") === 0 && robots_crawl_delay("User-agent: *\nCrawl-delay: 10 # polite\n") === 10);
check('the delay applies to several agents listed together', robots_crawl_delay("User-agent: Other\nUser-agent: *\nCrawl-delay: 12\n") === 12);

$seed = json_decode((string)file_get_contents($site . '/includes/seed.json'), true);
$el = array_values(array_filter($seed, static fn($i) => $i['seller'] === 'Elecrow'));
check('Elecrow is tracked: ten radios, a stick and an antenna', count($el) === 12 && count(array_filter($el, static fn($i) => str_starts_with($i['kind'], 'antenna'))) === 1);
check('every Elecrow listing is on its own page, on the U.S. runner, in dollars from the China warehouse', count(array_unique(array_column($el, 'url'))) === 12
    && count(array_filter($el, static fn($i) => $i['checker'] === 'remote' && $i['warehouse'] === 'cn' && str_starts_with($i['url'], 'https://www.elecrow.com/') && $i['mode'] === 'auto')) === 12);
check('the Elecrow listings are all Meshtastic radios or antennas, never plain LoRa parts', count(array_filter($el, static fn($i) => $i['firmware'] === 'meshtastic' || str_starts_with($i['kind'], 'antenna'))) === 12);

// ---- the runner tries a tracker call again only when the answer did not come from the tracker itself
check('a proxy in front saying 405 or 502, or no answer at all, is tried again', runner_should_retry(405) && runner_should_retry(502) && runner_should_retry(503) && runner_should_retry(0));
check('an answer from the tracker (marked -1), a bad token or a missing page is not tried again', !runner_should_retry(-1) && !runner_should_retry(401) && !runner_should_retry(403) && !runner_should_retry(404) && !runner_should_retry(200));
finish();
