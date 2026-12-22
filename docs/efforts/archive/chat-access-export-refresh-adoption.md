# Effort — Adopt ChatAccessKit's export refresh

**Status:** Ready · **Summary:** Replace `ChatAccessExportModel`'s background task, gating, and cancellation with the
shared export refresh in `ChatAccessKit`, keeping Fit Happens' export builder and Health read. No schema, sync,
export-format, or behavior change.

**Implements:** jon-platform [ADR-0011](../../../../jon-platform/docs/adr/0011-chat-access-export-refresh.md) D4 step 3. This
app's model was copied from Galavant's, which the kit was lifted from, so adopting it should change nothing a person can
see. Its blocker cleared: the package merged as jon-platform #198 (2026-11-28) with yes-chef #542, and Galavant adopted it
on 2026-12-13 (galavant `docs/efforts/archive/chat-access-export-refresh-adoption.md`), which is the closest model.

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
5. **Tests:** Fit Happens has no app test target, so the model gets no new test here. The lifecycle cases live in
   ChatAccessKit's tests and the export format in `FitHappensCore`'s. If the build closure grows logic beyond calling
   those, move that logic into `FitHappensCore` and test it there.

**Verification:** `scripts/check-drift.sh`, per `docs/verification.md`.

**Done when:** `ChatAccessExportModel` has no background-task or assertion code of its own, `scripts/check-drift.sh` passes, and closeout
runs (ADR-0005 D16). No device gate: Yes Chef's gate covers the shared lifecycle, and nothing here changes behavior.
