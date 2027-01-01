# No network: the pages are given here.

mock_provider "http" {
  mock_data "http" {
    defaults = {
      status_code      = 200
      response_headers = {}
      response_body    = "User-agent: *\nDisallow: /private\n"
    }
  }
}

variables {
  url = "https://example.com"
}

run "a_page_that_is_ready" {
  command = plan

  override_data {
    target = data.http.page
    values = {
      status_code      = 200
      response_headers = { "Content-Type" = "text/html" }
      response_body    = <<-HTML
        <!doctype html><html lang="en"><head>
        <title>Pear: a calendar for two</title>
        <meta content="Plan a week together." name="description">
        <meta name='viewport' content='width=device-width'>
        <meta property="og:image" content="https://example.com/card.jpg">
        <link rel="canonical" href="https://example.com/">
        <!-- <meta name="robots" content="noindex"> -->
        <script>const api = "http://localhost:3000"; // lorem ipsum</script>
        </head><body><h1>Pear</h1><a href="https://example.com/">home</a></body></html>
      HTML
    }
  }

  assert {
    condition     = output.ready && length(output.findings) == 0
    error_message = jsonencode(output.findings)
  }
}

run "a_page_that_is_not" {
  command = plan

  override_data {
    target = data.http.page
    values = {
      status_code      = 200
      response_headers = { "X-Robots-Tag" = "noindex" }
      response_body    = <<-HTML
        <html><head><title> Vite App </title>
        <meta property="og:image" content="/card.jpg">
        <link href="https://pear.vercel.app/" rel="canonical">
        </head><body><p>Lorem ipsum</p><a href="http://localhost:5173/login">log in</a></body></html>
      HTML
    }
  }

  expect_failures = [check.launch]

  assert {
    condition = output.findings == { "/" = [
      "the title is still a default: Vite App",
      "no description",
      "og:image isn't a whole address",
      "no viewport: a phone shows the page small",
      "noindex: search engines leave this page out",
      "canonical names another host: https://pear.vercel.app/",
      "lorem ipsum",
      "works on your own computer only: http://localhost:5173/login",
      "stands on a preview site: https://pear.vercel.app/",
    ] }
    error_message = jsonencode(output.findings)
  }
}

run "a_test_site_that_is_hidden" {
  command = plan

  variables {
    hidden = true
    ignore = ["no description", "no og:image", "no viewport"]
  }

  override_data {
    target = data.http.page
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "<title>Pear</title><meta name=robots content=\"noindex, nofollow\">"
    }
  }

  override_data {
    target = data.http.robots
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "User-agent: *\nDisallow: /\n"
    }
  }

  assert {
    condition     = output.ready
    error_message = jsonencode(output.findings)
  }
}

run "robots_that_shut_everybody_out" {
  command = plan

  variables {
    ignore = ["no "]
  }

  override_data {
    target = data.http.page
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "<title>Pear</title>"
    }
  }

  override_data {
    target = data.http.robots
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "User-agent: GPTBot\nDisallow: /\n\nUser-agent: *\r\nDisallow: /\r\n"
    }
  }

  expect_failures = [check.launch]

  assert {
    condition     = output.findings == { "/robots.txt" = ["Disallow: / keeps every search engine out"] }
    error_message = jsonencode(output.findings)
  }
}

run "robots_that_shut_one_out" {
  command = plan

  variables {
    ignore = ["no "]
  }

  override_data {
    target = data.http.page
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "<title>Pear</title>"
    }
  }

  override_data {
    target = data.http.robots
    values = {
      status_code      = 200
      response_headers = {}
      response_body    = "User-agent: *\nDisallow: /admin\n\nUser-agent: GPTBot\nDisallow: /\n"
    }
  }

  assert {
    condition     = output.ready
    error_message = jsonencode(output.findings)
  }
}

run "strict_fails" {
  command = plan

  variables {
    strict = true
  }

  override_data {
    target = data.http.page
    values = {
      status_code      = 503
      response_headers = {}
      response_body    = ""
    }
  }

  expect_failures = [check.launch, output.findings]
}

run "an_address_with_a_path" {
  command = plan

  variables {
    url = "https://example.com/shop"
  }

  expect_failures = [var.url]
}
