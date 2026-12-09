//! C8 lab reference solution: self-contained stdlib-only Rust lab exercising the
//! same `backlog-rank`, `capacity-plan`, and `done-gate` policies.
#![forbid(unsafe_code)]

/// Deterministic backlog ranking (`contracts/backlog-rank-v1.yaml`).
pub mod backlog_rank {
    use std::cmp::Ordering;

    /// One backlog item with positive `effort`.
    #[derive(Debug, Clone, PartialEq, Eq)]
    pub struct Item {
        pub id: String,
        pub value: u32,
        pub effort: u32,
        pub risk: u32,
    }

    /// Total order: higher `value / effort` first (cross-multiplied, zero rounding),
    /// then higher `risk`, then ascending `id`.
    pub fn compare(a: &Item, b: &Item) -> Ordering {
        let lhs = u64::from(b.value) * u64::from(a.effort);
        let rhs = u64::from(a.value) * u64::from(b.effort);
        lhs.cmp(&rhs)
            .then_with(|| b.risk.cmp(&a.risk))
            .then_with(|| a.id.cmp(&b.id))
    }

    /// Return a deterministically ranked copy of `items` without losing or duplicating any item.
    pub fn rank(items: &[Item]) -> Vec<Item> {
        let mut out = items.to_vec();
        out.sort_by(compare);
        out
    }
}

/// Sprint capacity planning with work conservation (`contracts/capacity-plan-v1.yaml`).
pub mod capacity_plan {
    /// A backlog item with its story-point estimate.
    #[derive(Debug, Clone, PartialEq, Eq)]
    pub struct Estimate {
        pub id: String,
        pub points: u32,
    }

    /// Sprint allocation plus overflow items that did not fit.
    #[derive(Debug, Clone, PartialEq, Eq, Default)]
    pub struct Plan {
        pub sprints: Vec<Vec<String>>,
        pub overflow: Vec<String>,
    }

    /// Place each item into the first sprint with enough remaining capacity;
    /// any item that fits no sprint goes into `overflow` so all work is conserved.
    pub fn plan(items: &[Estimate], capacity: u32, sprints: usize) -> Plan {
        let mut out = Plan {
            sprints: vec![Vec::new(); sprints],
            overflow: Vec::new(),
        };
        let mut used = vec![0u32; sprints];
        for item in items {
            let mut placed = false;
            for (idx, load) in used.iter_mut().enumerate() {
                if load.saturating_add(item.points) <= capacity {
                    *load += item.points;
                    out.sprints[idx].push(item.id.clone());
                    placed = true;
                    break;
                }
            }
            if !placed {
                out.overflow.push(item.id.clone());
            }
        }
        out
    }
}

/// Anti-vacuity Definition of Done gate (`contracts/done-gate-v1.yaml`).
pub mod done_gate {
    /// Outcome of one named verification check.
    #[derive(Debug, Clone, PartialEq, Eq)]
    pub struct CheckResult {
        pub name: String,
        pub passed: bool,
    }

    /// Gate verdict: `Done` only when at least one check ran and all passed.
    #[derive(Debug, Clone, PartialEq, Eq)]
    pub enum Verdict {
        Done,
        NotDone(Vec<String>),
        Empty,
    }

    impl Verdict {
        /// Exit code: 0 Done, 1 NotDone, 2 Empty.
        pub fn code(&self) -> u8 {
            match self {
                Self::Done => 0,
                Self::NotDone(_) => 1,
                Self::Empty => 2,
            }
        }
    }

    /// Evaluate a slice of check results: empty slice is `Verdict::Empty`,
    /// any failed check is `Verdict::NotDone`, all green is `Verdict::Done`.
    pub fn evaluate(checks: &[CheckResult]) -> Verdict {
        if checks.is_empty() {
            return Verdict::Empty;
        }
        let failed: Vec<String> = checks
            .iter()
            .filter(|c| !c.passed)
            .map(|c| c.name.clone())
            .collect();
        if failed.is_empty() {
            Verdict::Done
        } else {
            Verdict::NotDone(failed)
        }
    }
}
