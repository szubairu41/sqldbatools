{toc:minLevel=2|maxLevel=3|type=list|style=none|indent=20px}

h2. 1. Purpose
Record how the Project Zenith *Commitment screen* performs in PRD *before* the pagination release (PR 12965), so the same numbers can be measured after the release.
{info}Visibility only. Query tuning stays with SQLDBA.{info}

h2. 2. Scope

h3. 2.1 Tool and Coverage
||Item||Detail||
|Tool|SolarWinds DPA (SQLDBA's monitoring tool)|
|Monitored|PRD only: ZEN_ZENITH_PRD on rsnv43-pwnsqdb5, and CCBDB. DEV and TST are not monitored.|

h3. 2.2 Data Limits
||Item||Detail||
|Data kept|About one month (from Nov 12, 2026). No data for Dec 4 to 7.|
|Time range|Custom range is capped at 24 hours, so numbers are pulled one day at a time.|

h2. 3. The Baseline Query

h3. 3.1 Query Details
||Item||Value||
|DPA query hash|5876175176|
|Plan|6155201187 (same plan on every day measured)|
|Program|ProjectZenith (100%)|
|Main wait|ASYNC_NETWORK_IO, about 90 to 94% of total wait|
|DPA note|Plan does a full table/index scan|

h3. 3.2 What the Query Does
A SELECT of about 50 columns from *Commitment* with no WHERE, ORDER BY or OFFSET/FETCH. Every screen load returns every row and every column.
{code:language=sql|title=Shape of the current query (simplified)}
SELECT <about 50 columns>
FROM dbo.Commitment;
-- no WHERE, no ORDER BY, no OFFSET/FETCH
{code}

h3. 3.3 Why the Wait Is ASYNC_NETWORK_IO
SQL Server has the rows ready and waits for the app to take them. This is typical of loading a large result set into a client, and it is what pagination targets.

h2. 4. Baseline Numbers

h3. 4.1 Per-Day Results
||Day||Loads||Total wait||Avg per load||Worst hour (per load)||
|Mon Dec 8|8|~2 min|~14s|~31s (3-4 PM)|
|Tue Dec 9|~43|~15 min|~21s|~28s (1-2 PM)|
|Wed Dec 10|~64|~15 min|~14s|~28s (12-1 PM)|
|Thu Dec 11|~60|~15 min|~15s|~30s (10 PM)|
|Mon Dec 14|~52|~17 min|~20s|*~75s (2-3 PM)*|
{note}Dec 8 values are from DPA tooltips. Dec 9 to 14 are read from the charts, so treat them as approximate.{note}

h3. 4.2 Headline
{panel:title=Summary}
On a normal weekday the screen loads the full Commitment list about *50 to 60 times*, a typical load takes *15 to 20 seconds*, and users spend about *15 minutes a day* in total waiting on it.
{panel}

h3. 4.3 Top SQL Report (Dec 14)
{panel:title=ADD HERE}Attach DPA_Commitment_Baseline_2026-12-14.pdf{panel}

h2. 5. How to Reproduce

h3. 5.1 Steps
# DPA home > *rsnv43-pwnsqdb5* > *Trends*. Set a custom range of one day (12:00 AM to 12:00 AM).
# Under the chart: *Databases* tab > *ZEN_ZENITH_PRD*.
# *Programs* tab > *ProjectZenith*. (Mashup Engine is Power BI, not the app.)
# *SQL* tab > click hash *5876175176* > Query Detail.
# *Intelligent Analysis* tab > Executions chart: blue = runs per hour, pink = wait per run. Hover each point for values.
# Use the > arrow next to the date to move day by day.

h3. 5.2 Executions Chart
{panel:title=ADD HERE (optional)}Screenshot of the Intelligent Analysis Executions chart for Dec 14{panel}

h2. 6. After the Release

h3. 6.1 Release Details
||Item||Value||
|Release date|_To be added_|
|New query hash|_To be added_|

h3. 6.2 Comparison
_Same table as 4.1, for the first full week after the release. To be added._

h2. 7. Owner
||Owner||Last updated||
|Dev/Test DBA (Solomon)|Dec 17, 2026|