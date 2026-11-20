# TTSKY26e repository and submission checklist

This checklist adapts the college instructions to the active one-tile project.
The supplied original instructions are preserved locally in
the supplied college handout; they are excluded from the upload ZIP.

## Local project preparation

- [x] Root `info.yaml` declares `tiles: "1x1"`, the author and active top.
- [x] Top module uses the `tt_um_` prefix: `tt_um_vinay_mem_access`.
- [x] `src/` contains the three active RTL sources and shuttle configuration.
- [x] `test/` contains native, pin-level and autonomous demonstration benches.
- [x] `docs/info.md` describes operation, pins, tests and college credits.
- [x] README describes this project and provides runnable commands.
- [x] Test, GDS and documentation workflows are present in `.github/workflows/`.
- [x] Local lint, RTL tests, demo and existing physical checks passed.

Local results do not mark hosted GitHub Actions or shuttle submission complete.

## GitHub preparation (pending)

1. Upload the contents of `banked_memory_submission` as the repository root, including
   `.github/` and `.gitignore`. Do not nest that folder inside another directory.
2. Complete the project in your personal repository. Use the template linked
   from the actual TTSKY26e shuttle page to confirm current submission rules.
3. Commit/push and wait for **test**, **gds** (including precheck and gate tests),
   and **docs** workflows to succeed. Hosted jobs have not been run locally.
4. Import the completed repository into the designated college GitHub account,
   `RVCE-ECE`, following the college instructions. Confirm required repository
   visibility and configure Pages to deploy using GitHub Actions.
5. Set the repository description/About credits. Suggested text:

   > This project was executed by Vinay and Shylashree N from RVCE. We acknowledge
   > CoE-ICAS and the Dept. of ECE, RVCE, and thank Dr. H V Ravish Aradhya,
   > Dr. K. R. Usha Rani, Dr. K S Geetha and Dr. K N Subramanya for their support.

6. Check the author list before submission. The current metadata lists Vinay,
   Shylashree N and RV College of Engineering. Add other actual authors if needed.
7. Make the final commit and confirm all three workflows pass in the college
   repository too. Use that repository's Code-tab URL for submission.

## Purchase and submission (manual, pending)

Follow the college's account and payment instructions; the supplied instructions
specify the designated college account, **one tile**, and **no PCB option**.
Confirm those choices on the current shuttle site before purchase. No purchase,
account change, repository publication or submission has been performed here.

After setting the final repository URL on the existing shuttle project, use
**Submit a new revision** and confirm successful submission/tile assignment.
Do not treat editing the URL alone as proof of submission.
