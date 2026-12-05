# frozen_string_literal: true

require "test_helper"

class TestAPI < Minitest::Test
  def sample_source
    load_test_pages.first[:source]
  end

  def test_parse_returns_result_with_expected_attributes
    result = Readability.parse(sample_source, url: "http://fakehost/test/page.html")
    assert_kind_of Readability::Result, result
    assert_respond_to result, :content
    assert_respond_to result, :title
    assert_respond_to result, :excerpt
    assert_respond_to result, :byline
    assert_respond_to result, :text_content
    assert_respond_to result, :length
    assert_respond_to result, :site_name
    assert_respond_to result, :published_time
    assert_respond_to result, :dir
    assert_respond_to result, :lang
  end

  def test_parse_with_max_elems_to_parse_raises
    html = "<html><body><div>yo</div></html>"
    assert_raises(RuntimeError) do
      doc = Nokogiri::HTML5(html)
      Readability::Document.new(doc, max_elems_to_parse: 1).parse
    end
  end

  def test_parse_with_keep_classes_false_strips_classes
    html = "<html><body><div class='article-content'><p class='custom'>#{"hello world. " * 100}</p></div></body></html>"
    result = Readability.parse(html, keep_classes: false)
    refute_nil result
    # "custom" should be stripped, only preserved classes remain
    refute_includes result.content, 'class="custom"' if result
  end

  def test_parse_with_keep_classes_true_preserves_classes
    html = "<html><body><div class='article-content'><p class='custom'>#{"hello world. " * 100}</p></div></body></html>"
    result = Readability.parse(html, keep_classes: true)
    refute_nil result
    assert_includes result.content, "custom" if result
  end

  def test_custom_allowed_video_regex
    html = "<html><body><p>#{"Lorem ipsum dolor sit amet. " * 50}</p>" \
           '<iframe src="https://mycustomdomain.com/embed"></iframe></body></html>'
    result = Readability.parse(html, char_threshold: 20, allowed_video_regex: /.*mycustomdomain\.com.*/)
    refute_nil result
    assert_includes result.content, "mycustomdomain.com" if result
  end

  def test_classes_to_preserve
    html = "<html><body><div><p class='caption'>#{"text content here. " * 100}</p></div></body></html>"
    result = Readability.parse(html, classes_to_preserve: ["caption"])
    refute_nil result
    assert_includes result.content, 'class="caption"' if result
  end

  def test_convenience_parse_with_url
    result = Readability.parse("<html><body><p>#{"hello world. " * 100}</p></body></html>", url: "http://example.com")
    refute_nil result
    assert_kind_of Readability::Result, result
  end

  def test_readerable_convenience_method
    assert Readability.readerable?("<html><p>#{"hello there " * 50}</p></html>")
    refute Readability.readerable?("<html><p>short</p></html>")
  end

  def test_parse_returns_text_content_and_length
    html = "<html><body><p>#{"This is test content. " * 50}</p></body></html>"
    result = Readability.parse(html)
    refute_nil result
    if result
      assert_kind_of String, result.text_content
      assert_kind_of Integer, result.length
      assert_equal result.text_content.length, result.length
      assert result.length > 0
    end
  end

  def test_parse_with_nil_result_for_empty_doc
    result = Readability.parse("<html><body></body></html>")
    # Empty doc may return nil
    assert_nil result
  end

  def test_max_attributes_kwarg_raises_when_exceeded
    junk = (1..80).map { |i| "a#{i}=b" }.join(" ")
    html = "<html><head><meta #{junk}></head>" \
           "<body><p>#{"hello world. " * 100}</p></body></html>"
    assert_raises(ArgumentError) { Readability.parse(html, max_attributes: 50) }
  end

  def test_max_attributes_kwarg_allows_higher_limit
    junk = (1..80).map { |i| "a#{i}=b" }.join(" ")
    html = "<html><head><meta #{junk}></head>" \
           "<body><p>#{"hello world. " * 100}</p></body></html>"
    result = Readability.parse(html, max_attributes: 200)
    refute_nil result
  end

  def test_max_tree_depth_kwarg_raises_when_exceeded
    html = "<html><body>#{"<div>" * 60}<p>hello</p>#{"</div>" * 60}</body></html>"
    assert_raises(ArgumentError) { Readability.parse(html, max_tree_depth: 50) }
  end

  def test_max_tree_depth_kwarg_allows_higher_limit
    html = "<html><body>#{"<div>" * 60}<p>#{"hello world. " * 100}</p>#{"</div>" * 60}</body></html>"
    result = Readability.parse(html, max_tree_depth: 200)
    refute_nil result
  end

  # Short text makes parse retry on a re-parsed copy of a page that already passed the limits.
  def test_parse_limits_apply_when_retrying
    deep = "<div>" * 410 + "hello world"
    many_attributes = "<p #{(1..1050).map { |i| "a#{i}=b" }.join(" ")}>hello world</p>"

    assert_equal "hello world", Readability.parse(deep).text_content
    assert_equal "hello world", Readability.parse("<div>" * 50 + "hello world", max_tree_depth: 52).text_content
    assert_equal "hello world", Readability.parse(many_attributes, max_attributes: 1100).text_content
  end

  # Browsers replace a byte the page's charset doesn't define (0x98 in Windows-1251) with U+FFFD.
  def test_undefined_byte_in_declared_charset_is_replaced
    text = ("Привет, мир. " * 50 + "Пока").encode(Encoding::Windows_1251).b
    html = "<html><head><meta charset=\"windows-1251\"></head><body><p>".b + text + "\x98</p></body></html>".b

    assert_includes Readability.parse(html).text_content, "мир. Пока\uFFFD"
    assert_includes Readability.parse(html.dup.force_encoding(Encoding::Windows_1251)).text_content, "мир. Пока\uFFFD"
    assert Readability.readerable?(html)
  end

  def test_document_accepts_nokogiri_doc
    doc = Nokogiri::HTML5("<html><body><p>#{"Test content. " * 100}</p></body></html>")
    result = Readability::Document.new(doc).parse
    refute_nil result
    assert_kind_of Readability::Result, result
  end

  # Readability.js scores each paragraph with innerText.split(commas).length,
  # which counts a trailing comma's empty field.
  def test_paragraph_comma_score_counts_trailing_comma
    trailing = "<p>Alpha alpha alpha alpha alpha alpha, beta beta beta,</p>" * 4
    middle = "<p>Gamma gamma, delta delta, epsilon epsilon, zeta zeta.</p>" * 3
    html = "<html><body><div><div><div>TRAILING #{trailing}</div></div></div>" \
           "<div><div><div>MIDDLE #{middle}</div></div></div></body></html>"
    content = Readability.parse(html).content
    assert_includes content, "TRAILING"
    refute_includes content, "MIDDLE"
  end

  # Readability.js cleans conditionally when _getCharCount(node, ",") < 10:
  # ASCII commas only, trailing one included.
  def test_clean_conditionally_counts_ascii_commas_including_trailing
    paragraphs = "<p>#{"The quick brown fox jumps over the lazy dog. " * 3}</p>" * 6
    ten_commas = (1..10).map { |i| "<a href='/a#{i}'>link #{i}</a>, " }.join
    fullwidth = (1..12).map { |i| "<a href='/b#{i}'>链接#{i}</a>，" }.join
    html = "<html><body><div>#{paragraphs}<div>TEN #{ten_commas}</div>" \
           "<div>FULLWIDTH #{fullwidth}</div>#{paragraphs}</div></body></html>"
    content = Readability.parse(html).content
    assert_includes content, "TEN"
    refute_includes content, "FULLWIDTH"
  end

  # Readability.js treats a text node of only NBSP as whitespace, so <br>&nbsp;<br> splits a paragraph.
  def test_br_chain_with_nbsp_between_splits_paragraph
    paragraphs = "<p>#{"The quick brown fox jumps over the lazy dog, again and again. " * 2}</p>" * 6
    html = "<html><body><article><div>BEFORE<br>&nbsp;<br>AFTER #{paragraphs}</div></article></body></html>"
    assert_includes Readability.parse(html).content, "<p>BEFORE</p>"
  end

  # In Readability.js, comments split a div's text into separate text nodes,
  # so the whitespace-only ones are trimmed before it wraps the text in a <p>.
  def test_wrapped_text_split_by_comments_is_trimmed
    paragraphs = "<p>#{"The quick brown fox jumps over the lazy dog, again and again. " * 2}</p>" * 6
    html = "<html><body><article>#{paragraphs}<div>\n  <!-- a -->CAPTION<!-- b -->\n</div></article></body></html>"
    assert_includes Readability.parse(html).content, "<p>CAPTION</p>"
  end

  # Readability.js always runs _fixRelativeUris, so link handling must not depend on url:.
  def test_javascript_links_become_text_without_url
    paragraphs = "<p>#{"The quick brown fox jumps over the lazy dog, again and again. " * 2}</p>" * 6
    links = "<p>Click <a href='javascript:void(0)'>here</a> or <a href='javascript:go()'><b>there</b> now</a>, " \
            "<a href='/rel'>rel</a> <img src='pic.png'></p>"
    content = Readability.parse("<html><body><article>#{paragraphs}#{links}</article></body></html>").content

    assert_includes content, "Click here or <span><b>there</b> now</span>, <a href=\"/rel\">rel</a> <img src=\"pic.png\">"
  end

  # Ruby's URI::FTP#merge raises; Readability.js resolves links against ftp: URLs like any other.
  def test_resolves_links_against_ftp_urls
    links = "<p>#{"The quick brown fox jumps over the lazy dog, again and again. " * 12}" \
            "<a href='x'>x</a> <a href='/abs/p'>a</a> <a href='../up'>u</a> <img src='y.png'></p>"
    page = ->(head) { "<html><head>#{head}</head><body><article>#{links}</article></body></html>" }

    content = Readability.parse(page.call("<base href='ftp://x/d/'>"), url: "https://e.com/").content
    %w[ftp://x/d/x ftp://x/abs/p ftp://x/up ftp://x/d/y.png].each { |u| assert_includes content, u }

    content = Readability.parse(page.call(""), url: "ftp://x/dir/page").content
    %w[ftp://x/dir/x ftp://x/abs/p ftp://x/up ftp://x/dir/y.png].each { |u| assert_includes content, u }

    content = Readability.parse(page.call(""), url: "FTP://u:p@X.COM:2121/D/f").content
    assert_includes content, 'href="ftp://u:p@x.com:2121/D/x"'
  end

  # Like the WHATWG URL parser in Readability.js, only a fragment resolves against
  # a base with no path, such as mailto: or data:; other relative links stay as they are.
  def test_relative_links_against_base_without_path
    links = "<p>#{"The quick brown fox jumps over the lazy dog, again and again. " * 12}" \
            "<a href='x'>x</a> <a href='/abs'>a</a> <a href='#f'>f</a> <img src='y.png' srcset='y.png 1x, z.png 2x'></p>"
    page = ->(head) { "<html><head>#{head}</head><body><article>#{links}</article></body></html>" }

    content = Readability.parse(page.call("<base href='mailto:a@b'>"), url: "https://e.com/d/").content
    ['href="x"', 'href="/abs"', 'href="mailto:a@b#f"', 'src="y.png"', 'srcset="y.png 1x, z.png 2x"'].each { |s| assert_includes content, s }

    content = Readability.parse(page.call(""), url: "data:text/html,x").content
    ['href="x"', 'href="/abs"', 'href="#f"', 'src="y.png"'].each { |s| assert_includes content, s }

    content = Readability.parse(page.call("<base href='sub/#fr'>"), url: "about:blank").content
    ['href="x"', 'href="#f"'].each { |s| assert_includes content, s }
  end
end
