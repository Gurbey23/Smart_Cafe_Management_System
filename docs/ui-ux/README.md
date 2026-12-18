# Smart Café — UI/UX handoff

Final design revision — December 2026.

## Deliverables
- `design/Smart-Cafe.penpot`: original final user-supplied Penpot archive, authoritative design source. Import through the Penpot dashboard.
- `screens/`: SVG reference exports reconstructed from the final Penpot shape data, grouped by its nine pages. See [screen inventory](SCREEN_INVENTORY.md). These are not native Penpot exports; font rendering, raw SVG elements and canvas-level overlays may differ. Use Penpot when exact appearance matters.
- `prototype/Smart-Cafe-Interactive-Prototype.html`: interactive v3 demo; open locally in Chrome or Edge. No server required. This is a separate snapshot and may differ from the final Penpot file.
- `qa/`: original UAT plan and CSV preserved from the team repository snapshot. Test results are not asserted.

## Scope
Customer mobile and web, checkout, table map, waiter, barista, manager, design system and user flows. UI/UX handoff only; no production backend or frontend implementation. Demo code 9036 represents T08. Payments, QR, AI and order/stock data are simulated; not all controls are live or tested.

## Verification
Penpot archive integrity checked; SVG XML parsing and small raster rendering checked. Native Penpot import, visual parity and full browser UAT remain unverified. Existing QA files are retained as baseline; see `qa/REVISION_CHECKLIST.md` for additional acceptance checks.
