# Changelog

All notable changes to this project will be documented in this file.

## Unreleased

## 0.15.0 (2026-12-30)

- Allow any Nokogiri from 1.17 up, including 2.x and date-based versions. The old `~> 1.17` requirement held apps on Nokogiri 1.x. To stay on 1.x, add `gem "nokogiri", "~> 1.17"` to your Gemfile

## 0.14.1 (2026-12-27)

- Document that `parse` and `readerable?` raise `ArgumentError` for pages over `max_attributes` or `max_tree_depth`, that `parse` raises `RuntimeError` for pages over `max_elems_to_parse`, and that `max_attributes` also takes `-1` to disable the limit, with an example of rescuing them

## 0.14.0 (2026-12-05)

- Leave relative links as they are when the page URL or `<base href>` has no path to resolve against, such as `mailto:` or `data:`, as Readability.js does. Only `#fragment` links resolve against it

## 0.13.0 (2026-12-03)

- Remove `Scoring#get_char_count`. Parsing hasn't called it since 0.3.0, and it miscounted a trailing separator

## 0.12.0 (2026-12-03)

- Resolve relative links against `ftp:` page URLs and `<base href>` values, as Readability.js does, instead of raising `NoMethodError`
- Keep the user and password in resolved links (`http://user@Host/a/` gives `http://user@host/a/x`, not `http://host/a/x`)

## 0.11.0 (2026-11-28)

- Process links the same way whether or not `parse` is given `url:`, as Readability.js does. Without a URL, relative URLs are still left as they are
- Collapse runs of whitespace in the `<title>`, as Readability.js does: a title split over several lines now comes back on one line (`<title>\n  Hello\n  World\n</title>` gives `Hello World`)

## 0.10.0 (2026-11-23)

- Require Nokogiri 1.17 or later
- Parse about 5x faster with about 28% fewer allocations, and check `readerable?` about 2x faster. Trimming text was quadratic in the length of whitespace runs, several checks read the text of whole subtrees they didn't need, and every CSS query translated its selector to XPath again
- Trim whitespace around text wrapped into paragraphs the way Readability.js does when an HTML comment split the text

## 0.9.1 (2026-11-23)

- Stop `parse` and `readerable?` raising `Encoding::UndefinedConversionError` on a page with a byte its charset doesn't define, such as 0x98 in a Windows-1251 page. The byte becomes U+FFFD, as it does in browsers

## 0.9.0 (2026-11-21)

- Stop `parse` raising `ArgumentError` when it retries on a re-parsed copy of a page that passed `max_attributes` and `max_tree_depth`. The retry used Nokogiri's default limit of 400, so short pages nested about 400 deep failed even under the default limit of 1000

## 0.8.0 (2026-11-18)

- Treat Unicode spaces, such as non-breaking spaces, as whitespace the way Readability.js does when cleaning titles and splitting `<br>` chains (`Headline&nbsp;|&nbsp;Site` now gives `Headline`)

## 0.7.0 (2026-11-11)

- Count commas the way Readability.js does when scoring paragraphs and cleaning conditionally: trailing commas now count, and the conditional-clean check counts only ASCII commas (#16)

## 0.6.0 (2026-10-22)

- Require Ruby 3.3 or later
- Skip JSON-LD scripts with an unexpected shape, such as `null`, instead of raising an error
- Ignore JSON-LD authors that are not objects (`"author": ["Hannah Surname"]` gave the byline `"name"`)
- Trim Unicode whitespace, such as non-breaking spaces, from bylines
- Ignore `article:author` values with any URL scheme, such as `mailto:`, not only HTTP and HTTPS

## 0.5.0 (2026-04-17)

- Add `max_attributes` kwarg to `Readability.parse` and `Readability.readerable?` for configuring the per-element attribute limit at parse time (default `1000`)
- Add `max_tree_depth` kwarg to `Readability.parse` and `Readability.readerable?` for configuring the document tree depth limit at parse time (default `1000`, `-1` to disable)

## 0.4.0 (2026-04-17)

- Handle JSON-LD objects with multiple `@type` values (#10)

## 0.3.1 (2026-04-16)

- Fix `bin/release` to check published RubyGems version before releasing
- Re-add `bundler/gem_tasks` to Rakefile (required by release workflow)
- Update Minitest to ~> 6.0

## 0.3.0 (2026-04-14)

- Performance: replace innerHTML retry with fresh document parse (fixes Nokogiri node cache memory leak)
- Performance: cache `get_inner_text` in hot paths to avoid repeated subtree walks
- Performance: batch CSS queries in `clean_conditionally` (4 queries down to 1 per candidate)
- Performance: merge br/hr CSS queries, short-circuit element count guard
- Performance: memoize parse results in test suite (6x faster, ~10s vs ~60s)
- Add benchmark harness with `rake benchmark`
- Add release workflow with trusted publishing via OIDC
- Add `bin/release` for version bumping
- Add `bin/console` for interactive development
- Add Dependabot configuration
- Add README

## 0.2.0 (2026-04-13)

- Initial release
- Feature-complete Ruby port of Mozilla Readability.js
- Pass all 130 Mozilla test fixtures (1051 tests)
- `Readability.parse(html)` extracts article content, title, byline, excerpt, and metadata
- `Readability.readerable?(html)` for quick readability check
- Lower-level `Readability::Document.new(doc).parse` API
- 97.6% line coverage, 90.8% branch coverage
