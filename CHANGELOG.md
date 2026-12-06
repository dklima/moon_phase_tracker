# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.1.0] - 2026-12-06

### Breaking

- **Five unused public methods removed**
  - `Tracker#current_year_phases`
  - `Phase::Mapper.available_phase_names`
  - `Phase::Mapper.available_phase_types`
  - `Phase::Mapper.valid_phase_name?`
  - `Phase::Mapper.valid_phase_type?`
- **`Phase#to_h` no longer returns `iso_date`**
  - It held the same value as `date`, so callers reading one key saw no change
- **`Tracker.month_name` returns `nil` outside 1..12**
  - It used to wrap around, so `month_name(0)` returned `"December"`
- **`Tracker#all_phases_from_date` validates `num_cycles`**
  - Accepted range is 1 to 24, because 25 cycles would pass the API's 99-phase cap

### Fixed

- **Interpolated phases landed near the next major phase**
  - `PhaseInterpolator` added the whole-day span and the full clock span together,
    then halved the sum, so the result sat almost a full interval past the first
    major phase instead of at its midpoint
  - Example: `all_phases_for_month(2025, 8)` returned Waxing Crescent on
    2025-08-12 13:16, it now returns 2025-08-08 13:16. Anything that stored these
    timestamps sees different values
  - `offset_ratio` was 0.5 in every entry and never varied, so it is gone from
    `INTERMEDIATE_PHASES`
- **`LunarCalculator` rewrote the `Time` its caller passed in**
  - `Time#utc` rewrites its receiver in place, so `phase_at(t)` left `t` in UTC
  - It now converts a copy, and the redundant `Time#utc` calls are gone
- **`all_phases_for_month` interpolated on a partial month**
  - It filtered the API response to one month before interpolating, so a major
    phase falling just outside the month was missing and the phases around it had
    no pair to interpolate against
  - It now interpolates the full year and filters the result
- **`RateLimiter` gave opposite answers when rate limiting was off**
  - `MOON_PHASE_RATE_LIMIT=0` stops the bucket refilling, so `throttle` computed
    an infinite wait and `sleep` raised `RangeError: Inf out of Time range`
  - `can_proceed?` read the empty bucket and stayed `false` forever, so an app
    that gates on it blocked on a limiter configured as disabled
  - Both entry points now check the rate before touching the bucket
- **`Tracker#phase_at` dropped the clock time from a `Time`**
  - `DateParser` converted `Time` to `Date`, so `phase_at(Time)` and
    `MoonPhaseTracker.phase_at(Time)` disagreed on the minute
- **`CycleEstimator` always labelled the estimate "New Moon"**
  - The name was hardcoded, so the estimate after a New Moon also read "New Moon"
  - It now maps each major phase to the phase that follows it, and skips estimation
    for a phase type outside that map
- **`Client` accepted a response that was not a JSON object**
  - An array, number or `null` body reached `data["error"]` and raised
    `TypeError` or `NoMethodError` instead of `APIError`. A bare string body
    passed the check and returned an empty phase list
- **`Client` validators were duplicates of `Validators`**
  - `Client` now includes `Validators`, and `validate_date_format!` moved in with
    the other four, so one module holds every range and format rule
  - `all_phases_from_date` multiplies by `PHASES_PER_CYCLE` instead of a literal 4,
    so the request size and the cycle cap derive from the same number

### Removed

- **`Client#@uri_cache`**
  - Building a request URI costs about 9 microseconds, against a request that
    takes about 100 milliseconds, so the cache never paid for its memory

### Changed

- **`release.yml` reuses `main.yml`**
  - The release workflow called Brakeman, RuboCop and RSpec inline with its own
    copies of each step. It now runs `main.yml` as a reusable workflow and
    publishes only after that passes
  - `rubygems/configure-rubygems-credentials` is pinned to a commit SHA instead
    of a moving branch
- **Gem no longer packages `sig/` and `context7.json`**
- **CI no longer uploads the Brakeman JSON report**

## [2.0.0] - 2026-12-05

### Breaking

- **Ruby 4.0 required**
  - `required_ruby_version` is now `>= 4.0`, dropping Ruby 3.2, 3.3 and 3.4
  - CI runs Ruby 4.0.10 only, in both `main.yml` and `release.yml`
  - `Gemfile.lock` bumped minitest, prism and unicode-emoji so it installs on Ruby 4

### Security

- **Server text no longer reaches `APIError` messages**
  - `APIError` messages now carry only gem-computed values, such as the HTTP
    status code
  - Removed the server's `error` field, the HTTP reason phrase, and
    `JSON::ParserError#message`, which echoes the response body
  - `cause: nil` on the malformed-response path, because the original exception
    still held the remote text
  - `Net::HTTPBadResponse` now maps to `APIError`. It used to reach callers raw,
    with the remote status line in its message
  - `NetworkError` messages are fixed text now. They no longer interpolate the
    underlying error message or keep it as `cause`
  - `Net::HTTPRetriableError` is not a `Net::HTTPError` subclass, so 5xx status
    lines reached callers raw. It now maps to `NetworkError`
  - Date errors no longer embed the parser's message or keep it as `cause`, in
    `DateParser` and `LunarCalculator`

### Fixed

- **Error classes were unreachable**
  - In `Client#make_request`, `Net::TimeoutError` does not exist in the locked
    net-http 0.6.0, so evaluating that rescue clause raised `NameError` and
    masked the real error
  - Every `APIError` and `NetworkError` the gem documented was unreachable on
    that path
  - Added `spec/moon_phase_tracker/client_spec.rb` covering the error paths

## [1.3.2] - 2025-08-04

### Changed
- **Phase Class Refactoring**
  - Refactored `Phase` class following SOLID principles  
  - Extracted specialized components: `Parser`, `Formatter`, `Comparator`, `Mapper`
  - Applied Single Responsibility Principle with dedicated phase/ namespace
  - Improved error handling with graceful degradation
  - Enhanced code maintainability while preserving 100% API compatibility
  - All 53 tests continue to pass with identical functionality

## [1.3.1] - 2025-08-04

### Changed
- **Major Code Refactoring**
  - Refactored `Tracker` class following SOLID principles
  - Extracted specialized services: `PhaseQueryService`, `PhaseFormatter`, `DateParser`, `Validators`
  - Refactored `PhaseCalculator` class with composition over inheritance
  - Extracted specialized classes: `PhaseInterpolator`, `CycleEstimator`
  - Applied Single Responsibility Principle across all classes
  - Implemented early return patterns for better code flow
  - Improved method naming and code organization
  - Added comprehensive English comments for maintainability

### Technical
- **Architecture Improvements**
  - Converted large classes into smaller, focused service objects
  - Improved testability and maintainability through better separation of concerns
  - Enhanced code readability with descriptive method and variable names
  - Eliminated code duplication and improved DRY principles
  - Better error handling with specific exception types
  - Removed generic `rescue StandardError` anti-patterns

## [1.3.0] - 2025-08-04

### Added
- **Rate Limiting Support**
  - Implemented configurable rate limiting using token bucket algorithm
  - Default rate limit: 1 request per second with burst size of 1
  - New `RateLimiter` class with thread-safe token bucket implementation
  - Environment variable configuration: `MOON_PHASE_RATE_LIMIT` and `MOON_PHASE_BURST_SIZE`
  - Rate limiting can be disabled by setting `MOON_PHASE_RATE_LIMIT=0`
  - Added `rate_limit_info` method to inspect current rate limiting configuration
  - Custom rate limiter can be passed to `Tracker.new(rate_limiter: custom_limiter)`

### Changed
- **Client API Updates**
  - `Client.new` now accepts optional `rate_limiter` parameter
  - `Tracker.new` now accepts optional `rate_limiter` parameter
  - All API requests are now automatically rate limited by default

### Technical
- Added comprehensive test coverage for rate limiting functionality
- Added `examples/rate_limiting_example.rb` demonstrating all rate limiting features
- Updated documentation with rate limiting configuration and usage examples

## [1.2.0] - 2025-08-04

### Added
- **8 Moon Phases Support**
  - Complete support for all 8 lunar phases instead of just 4 major phases
  - Added intermediate phases: Waxing Crescent 🌒, Waxing Gibbous 🌔, Waning Gibbous 🌖, Waning Crescent 🌘
  - New `PhaseCalculator` class for interpolating intermediate phases between major phases
  - `interpolated` attribute on `Phase` class to distinguish calculated from official phases
  
- **New Public API Methods**
  - `MoonPhaseTracker.all_phases_for_month(year, month)` - Get all 8 phases for a specific month
  - `MoonPhaseTracker.all_phases_for_year(year)` - Get all 8 phases for a year
  - `MoonPhaseTracker.all_phases_from_date(date, num_cycles)` - Get all 8 phases from a specific date
  
- **Enhanced Phase Representation**
  - Updated `PHASE_SYMBOLS` constant with all 8 phase emojis
  - Updated `PHASE_NAMES` mapping to include intermediate phases
  - Visual indicator (`~`) for interpolated phases in formatted output
  - Enhanced `format_phases` method to show major vs interpolated phase counts

- **Examples & Documentation**
  - New `examples/eight_phases_example.rb` demonstrating 8-phase functionality
  - Comprehensive comparison between 4-phase and 8-phase outputs
  - Phase symbols reference with visual emojis

### Changed
- **Precision & Accuracy**
  - Interpolation algorithm provides ~85-90% accuracy for intermediate phases
  - Suitable for lunar calendar applications requiring higher phase granularity
  - Maintains backward compatibility with existing 4-phase API methods

## [1.1.0] - 2025-08-04

### Changed
- **BREAKING CHANGE**: Date format standardized to ISO 8601 (YYYY-MM-DD)
  - `Phase#formatted_date` now returns dates in ISO 8601 format instead of DD/MM/YYYY
  - `Phase#to_s` output format updated to use ISO 8601 dates
  - All documentation and examples updated to reflect new date format

- **Internationalization Updates**
  - User interface completely translated to American English
  - Error messages now in English instead of Brazilian Portuguese
  - Month names in `Tracker.month_name` changed from Portuguese to English
  - Console messages and examples translated to English
  - `Phase#to_s` separator changed from "às" to "at"
  
- **Date/Time Consistency**
  - All date representations now use consistent ISO 8601 format
  - Improved international compatibility and API consistency
  - Enhanced sorting and comparison reliability

## [1.0.0] - 2025-08-04

### Added
- **Core Functionality**
  - Integration with USNO Navy API 4.0.1 for accurate moon phase data
  - `MoonPhaseTracker.phases_for_month(year, month)` - Get phases for a specific month
  - `MoonPhaseTracker.phases_for_year(year)` - Get all phases for a year
  - `MoonPhaseTracker.phases_from_date(date, num_phases)` - Get phases from a specific date

- **Phase Representation**
  - `Phase` class with emoji symbols for each moon phase (🌑🌓🌕🌗)
  - ISO 8601 date formatting (YYYY-MM-DD)
  - Multiple output formats (string, hash, formatted display)
  - Phase comparison and sorting capabilities

- **Tracker Interface**
  - `Tracker` class for advanced moon phase operations
  - `current_month_phases` and `current_year_phases` convenience methods
  - `next_phase` to get the upcoming moon phase
  - `format_phases` with English month names

- **HTTP Client**
  - Robust HTTP client with timeout handling
  - URI caching for performance optimization
  - Comprehensive error handling (network, API, parsing)
  - User-Agent header with gem version

- **Error Handling**
  - Custom exception hierarchy (`APIError`, `NetworkError`, `InvalidDateError`)
  - Input validation for dates, years, and phase counts
  - English error messages

- **Testing & Documentation**
  - Complete RSpec test suite with 21 passing tests
  - Aggregate failure testing approach for efficiency
  - Mocked API responses for reliable testing
  - Comprehensive README with usage examples
  - Interactive console with helpful examples
  - Usage example script in `examples/` directory

- **Dependencies**
  - `net-http ~> 0.4` for HTTP requests
  - `json ~> 2.7` for JSON parsing
  - Ruby 3.2.0+ compatibility

### Technical Details
- API endpoint: `https://aa.usno.navy.mil/api/moon/phases/`
- All times provided in Universal Time (UTC)
- Supports date range from 1700 to current year + 10
- Phase count range: 1-99 phases per request
