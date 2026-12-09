use agile_gates_lab::backlog_rank::{self, Item};
use agile_gates_lab::capacity_plan::{self, Estimate};
use agile_gates_lab::done_gate::{self, CheckResult, Verdict};

fn item(id: &str, value: u32, effort: u32, risk: u32) -> Item {
    Item {
        id: id.to_string(),
        value,
        effort,
        risk,
    }
}

fn est(id: &str, points: u32) -> Estimate {
    Estimate {
        id: id.to_string(),
        points,
    }
}

#[test]
fn backlog_ranks_by_value_per_effort_not_raw_value() {
    let items = vec![
        item("BIG-SLOW", 10, 5, 1), // ratio 2.0
        item("QUICK-WIN", 6, 2, 1), // ratio 3.0
    ];
    let ranked = backlog_rank::rank(&items);
    let ids: Vec<&str> = ranked.iter().map(|i| i.id.as_str()).collect();
    assert_eq!(ids, vec!["QUICK-WIN", "BIG-SLOW"]);
}

#[test]
fn backlog_tiebreaks_by_higher_risk_then_id() {
    let items = vec![item("B", 4, 2, 1), item("C", 4, 2, 3), item("A", 4, 2, 3)];
    let ranked = backlog_rank::rank(&items);
    let ids: Vec<&str> = ranked.iter().map(|i| i.id.as_str()).collect();
    assert_eq!(ids, vec!["A", "C", "B"]);
}

#[test]
fn backlog_rank_is_deterministic_and_conserves_items() {
    let items = vec![
        item("S3", 5, 3, 2),
        item("S1", 9, 3, 1),
        item("S2", 6, 2, 4),
    ];
    let r1 = backlog_rank::rank(&items);
    let r2 = backlog_rank::rank(&items);
    assert_eq!(r1, r2);
    // Conservation: the ranked list holds exactly the input items, none lost, duplicated or replaced.
    let mut ranked_sorted = r1.clone();
    ranked_sorted.sort_by(|a, b| a.id.cmp(&b.id));
    let mut input_sorted = items.clone();
    input_sorted.sort_by(|a, b| a.id.cmp(&b.id));
    assert_eq!(ranked_sorted, input_sorted);
    // Order: S2 and S1 tie at ratio 3.0, the higher risk (S2) wins; S3 (ratio 1.67) is last.
    let ids: Vec<&str> = r1.iter().map(|i| i.id.as_str()).collect();
    assert_eq!(ids, vec!["S2", "S1", "S3"]);
}

#[test]
fn backlog_ranks_by_exact_integer_ratio_not_float_division() {
    // 4294967295/4294967294 and 4294967294/4294967293 differ by about 5e-20, far below f64
    // resolution, so an f64 division ties them and the risk tiebreak would put X first.
    // Exact cross-multiplication puts Y (the larger ratio) first.
    let items = vec![
        item("X", 4_294_967_295, 4_294_967_294, 9),
        item("Y", 4_294_967_294, 4_294_967_293, 1),
    ];
    let ranked = backlog_rank::rank(&items);
    let ids: Vec<&str> = ranked.iter().map(|i| i.id.as_str()).collect();
    assert_eq!(ids, vec!["Y", "X"]);
}

#[test]
fn capacity_plan_respects_sprint_cap_and_puts_rest_in_overflow() {
    let items = vec![est("A", 5), est("B", 4), est("C", 3), est("D", 6)];
    let p = capacity_plan::plan(&items, 8, 2);
    // Sprint 0: A(5) + C(3) = 8; Sprint 1: B(4); Overflow: D(6)
    assert_eq!(p.sprints[0], vec!["A", "C"]);
    assert_eq!(p.sprints[1], vec!["B"]);
    assert_eq!(p.overflow, vec!["D"]);
}

#[test]
fn capacity_plan_conserves_every_item_even_with_zero_sprints() {
    let items = vec![est("X", 2), est("Y", 3)];
    let p = capacity_plan::plan(&items, 10, 0);
    assert!(p.sprints.is_empty());
    assert_eq!(p.overflow, vec!["X", "Y"]);
}

#[test]
fn capacity_plan_puts_oversized_item_in_overflow() {
    let items = vec![est("GIANT", 15), est("SMALL", 3)];
    let p = capacity_plan::plan(&items, 8, 1);
    assert_eq!(p.sprints[0], vec!["SMALL"]);
    assert_eq!(p.overflow, vec!["GIANT"]);
}

#[test]
fn done_gate_refuses_empty_check_list_as_empty() {
    let v = done_gate::evaluate(&[]);
    assert_eq!(v, Verdict::Empty);
    assert_eq!(v.code(), 2);
}

#[test]
fn done_gate_fails_when_any_check_is_red() {
    let checks = vec![
        CheckResult {
            name: "fmt".into(),
            passed: true,
        },
        CheckResult {
            name: "clippy".into(),
            passed: false,
        },
    ];
    let v = done_gate::evaluate(&checks);
    assert_eq!(v, Verdict::NotDone(vec!["clippy".into()]));
    assert_eq!(v.code(), 1);
}

#[test]
fn done_gate_passes_only_when_non_empty_and_all_green() {
    let checks = vec![
        CheckResult {
            name: "fmt".into(),
            passed: true,
        },
        CheckResult {
            name: "test".into(),
            passed: true,
        },
    ];
    let v = done_gate::evaluate(&checks);
    assert_eq!(v, Verdict::Done);
    assert_eq!(v.code(), 0);
}
