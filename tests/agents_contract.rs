use std::fs;

// AGENTS.md repeats the contract so agents read it; this keeps the copy equal to the policy.
#[test]
fn agents_md_contract_matches_the_policy() {
    let agents = read("AGENTS.md").expect("read AGENTS.md");
    let expected = policy_lines().expect("read the rules in .charter/rules.toml");
    assert_eq!(contract_lines(&agents), expected);
}

fn contract_lines(agents: &str) -> Vec<String> {
    agents
        .lines()
        .skip_while(|line| *line != "## Engineering contract")
        .skip(1)
        .take_while(|line| !line.starts_with("## "))
        .filter(|line| is_numbered(line))
        .map(String::from)
        .collect()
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

fn is_numbered(line: &str) -> bool {
    line.split_once(". ")
        .is_some_and(|(number, _)| !number.is_empty() && number.chars().all(|c| c.is_ascii_digit()))
}
