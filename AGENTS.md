# Staff Engineer release checklist

This public repository is a generated mirror. Make changes in the source skills repository and publish through its release workflow. Keep the root and plugin READMEs, marketplace and plugin manifests, free list, updater, help and release version aligned. Never copy premium implementations, private notes or credentials into the mirror.

For every skill change also sync staffengineer.dev, pricing, skill pages, release notes and feed, discovery files, email announcements and listing copy. Verify the published plugin, both installation paths and the live pages. Follow the source and site AGENTS.md checklists.

For the Claude directory submit only `directory/staff-engineer` on the generated mirror's stable branch. Keep `plugins/staff-engineer` as the executable GitHub marketplace build. Verify both manifests and the same six names, review every directory instruction for external actions, run the package isolation tests and revalidate the exact release commit in Anthropic’s portal. Keep directory approval status separate from marketplace availability.

Anthropic's review of the directory package matches words and refuses text that reads like setup steps. Write the six directory skills and their README as read-only guidance in plain words: no commands, no setup steps, no names of tools, files or settings, no addresses, links or contact details. The local validator cannot predict this review. Treat a version as accepted only when Anthropic's portal shows an approved result for the exact stable commit, and leave publishing to the owner. The source repository's AGENTS.md holds the full list and the procedure.

## Failing checks

Stop on the first failed platform. Cancel outstanding test jobs for that change, keep the failing PR blocked and investigate the first failure immediately. Open a new fix PR from the source repository with regression coverage. Keep the release blocked until every required platform passes. Never interrupt an in-flight production deployment to cancel tests.
