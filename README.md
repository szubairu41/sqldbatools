1. Start from a fresh Development branch

• In Visual Studio 2022, open Git Changes (View → Git Changes).
• Switch to your local Development branch and click Pull. That gets you the latest code, which is what has kept you out of merge-conflict trouble.

2. Create your feature branch

• Branch dropdown (bottom right of VS) → New Branch.
• Base it on Development, give it a name in the team's style (like feature/glossary-import or QCAggregateCleanup), and leave Checkout branch checked.

3. Add your scripts and commit

• Put your .sql files (tables, procedures, triggers) in the right folders of the repo.
• In Git Changes, stage the files, write a clear commit message (put the ADO work item number in it), and click Commit Staged.

4. Push to Azure DevOps

• Click Push, or Publish Branch the first time.

5. Open the PR in ADO

• In the browser, go to Repos → Pull Requests → New pull request. ADO usually shows a "Create a pull request" banner right after you push.
• Source is your branch and target is Development.
• Fill in the title and description, link the work item (Bug/PBI number), and add reviewers (Ian or whoever owns that area).
• Click Create.

6. Respond to review and complete

• If it shows conflicts, pull Development fresh again and merge it into your branch. The team uses merge, not rebase, per Ian. Fix the conflicts in the VS merge editor, then commit and push.
• Once it's approved, Complete the PR and delete the source branch.