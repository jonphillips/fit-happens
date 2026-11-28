# Effort — Adopt ChatAccessKit's export refresh

**Status:** Blocked · **Summary:** Replace `ChatAccessExportModel`'s background task, gating, and cancellation with the
shared export refresh in `ChatAccessKit`, keeping Fit Happens' export builder and Health read. Blocked until Yes Chef's
`chat-access-export-refresh` Part 1 merges the package. No schema, sync, export-format, or behavior change.

**Implements:** jon-platform [ADR-0011](../../../jon-platform/docs/adr/0011-chat-access-export-refresh.md) D4 step 3. This
app's model was copied from Galavant's, which the kit was lifted from, so adopting it should change nothing a person can
see. The architect flips this brief to Ready once the package PR merges.

## The work

1. **`FitHappens/ChatAccessExportModel.swift`:** keep the type, its Settings surface, `ChatExportRows`, `readHealth`, and
   the `fitHappensChatAccessEnabled` app-storage flag. Hand the lifecycle to the kit. The build closure fetches the rows,
   reads Health, and runs `FitHappensChatExportBuilder.make` and `encoded()`, as `performExport` and `encodeExport` do
   today. `isEnabled` reads the flag.
2. **Switching chat access keeps its behavior:** on forces an export (`refresh()`), and off cancels one in flight (the
   kit's cancel entry point).
3. **Delete** `ChatAccessBackgroundTaskClient` and `ChatAccessExportAssertion` in favor of the kit's client.
   `FitHappensApp`'s background call goes to the kit's background entry point.
4. **Messages:** word the kit's outcome with today's strings ("An export is already being written." and the others).
   An error after switching off stays silent, as now.
5. **Tests:** this model has none today. Add one that a refresh writes an export decoding as Fit Happens' format, through
   the injected folder, and one that switching off cancels a running export. The lifecycle cases live in the kit.

**Verification:** `scripts/check-drift.sh`, per `docs/verification.md`.

**Done when:** `ChatAccessExportModel` has no background-task or assertion code of its own, the tests pass, and closeout
runs (ADR-0005 D16). No device gate: Yes Chef's gate covers the shared lifecycle, and nothing here changes behavior.
