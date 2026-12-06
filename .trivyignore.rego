package trivy

import rego.v1

default ignore := false

# Findings published in the last 60 days are inside the fix window, so only
# older fixable findings fail the scan.
ignore if {
	published := time.parse_rfc3339_ns(input.PublishedDate)
	time.now_ns() - published < time.parse_duration_ns("1440h")
}
