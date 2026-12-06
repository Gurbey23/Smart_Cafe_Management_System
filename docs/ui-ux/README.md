# Smart Café — UI/UX and QA handoff

Prepared for Team 12. Scope: customer mobile/web, waiter mobile, barista and manager web, design system, user flows and acceptance test planning.

## Getting started
- Import `design/Smart-Cafe.penpot` into Penpot for the original design workspace.
- Open `prototype/Smart-Cafe-Interactive-Prototype.html` locally in a browser. Choose a role and use the action panel; this is a static navigation demonstration, not a running application.
- Use `screens/` for individual SVG assets. The manager menu, save and delete screens and the UAT diagrams use the latest corrected standalone exports.
- Read the specifications and `qa/uat-test-cases.csv` before implementation and testing.

## Implementation context
The Team 12 technical document v9 describes Flutter customer/waiter clients, React customer/admin web clients and a Java Spring Boot REST backend with JWT/RBAC and deterministic allergen verification. These files are design deliverables, not frontend or backend implementation.

## Status
Design assets prepared; native Penpot interactions not implemented. Browser prototype has 129 declared navigation links; runtime interaction testing is pending. All 32 UAT cases are Not run. See OPEN_DECISIONS.md before treating proposed behavior as a backend contract.

The folder layout is proposed; coordinate with the team before merging. Do not enter real payment details. The Penpot export is preserved as supplied; the separate SVGs are the reference for corrected assets if discrepancies arise.
