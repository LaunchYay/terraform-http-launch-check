output "findings" {
  description = "Per page what was found. Pages where nothing was found aren't in it."
  value       = local.findings

  precondition {
    condition     = !var.strict || length(local.lines) == 0
    error_message = "${local.site}\n${join("\n", local.lines)}"
  }
}

output "ready" {
  description = "True when nothing was found."
  value       = length(local.lines) == 0
}
