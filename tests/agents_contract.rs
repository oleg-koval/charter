use std::fs;

// AGENTS.md repeats the contract so agents read it; this keeps the copy equal to the policy.
#[test]
fn agents_md_contract_matches_the_policy() {
    let agents = read("AGENTS.md").expect("read AGENTS.md");
    let expected = policy_lines().expect("read the rules in .charter/rules.toml");
    let stale: Vec<&String> = expected
        .iter()
        .filter(|line| !agents.lines().any(|candidate| candidate == line.as_str()))
        .collect();
    assert!(
        stale.is_empty(),
        "AGENTS.md lacks these policy lines:\n{stale:#?}"
    );
    let numbered = agents.lines().filter(|line| is_contract_line(line)).count();
    assert_eq!(
        numbered,
        expected.len(),
        "AGENTS.md lists a rule the policy lacks"
    );
}

fn policy_lines() -> Option<Vec<String>> {
    let policy: toml::Table = read(".charter/rules.toml")?.parse().ok()?;
    let rules = policy.get("rule")?.as_array()?;
    rules.iter().map(policy_line).collect()
}

fn policy_line(rule: &toml::Value) -> Option<String> {
    let id = rule.get("id")?.as_str()?;
    let text = rule.get("text")?.as_str()?;
    Some(format!("{}. {text}", id.trim_start_matches('C')))
}

fn read(path: &str) -> Option<String> {
    fs::read_to_string(format!("{}/{path}", env!("CARGO_MANIFEST_DIR"))).ok()
}

fn is_contract_line(line: &str) -> bool {
    line.split_once(". ")
        .is_some_and(|(number, _)| !number.is_empty() && number.chars().all(|c| c.is_ascii_digit()))
}
