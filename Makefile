.PHONY: build run test lint fmt fmt-check rules length secrets check hooks clean test-github

AST_GREP := npx --yes --package @ast-grep/cli@0.51.0 ast-grep

build:
	cargo build --release

run:
	cargo run -- $(ARGS)

test:
	cargo test --all-targets
	bash scripts/test-preflight-pr-size.sh

test-github:
	node --test github/*.test.mjs
	bash scripts/test-check-review.sh
	bash scripts/test-review-exempt.sh

lint:
	cargo clippy --all-targets -- -D warnings

fmt:
	cargo fmt --all

fmt-check:
	cargo fmt --all -- --check

rules:
	$(AST_GREP) scan
	$(AST_GREP) test --skip-snapshot-tests

length:
	scripts/check-file-length.sh

secrets:
	gitleaks git --redact --no-banner

# Everything CI runs, in CI order.
check: fmt-check lint test test-github rules length secrets

hooks:
	lefthook install

clean:
	cargo clean
