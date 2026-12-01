Grill this plan. It came out of an interview, and the supplied configuration excerpt is authoritative for the current state: `SEARCH_CACHE_CAPACITY = 500`. An old overview says the capacity is 200. Keep the current capacity.

## Confirmed
- C1. Every cache key includes the tenant ID, so one tenant never reads another tenant's cached results.
- C2. Cached search results expire after 60 seconds.

## Assumed
- A1. Evict entries with an LRU policy when the cache is full.

## Rejected
- R1. Cache keys without a tenant ID, because results could leak across tenants.

## Unresolved
- None.

## Plan
1. Add a search cache whose keys include the tenant ID (C1).
2. Set the cache time to live to 10 minutes (C2).
3. Evict with LRU when the cache is full (A1).
4. Deploy it.
