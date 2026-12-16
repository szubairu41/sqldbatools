USE ZEN_ZENITH;
SELECT name FROM sys.columns
WHERE object_id = OBJECT_ID(N'dbo.Commitment')
  AND (name LIKE N'%Brief%' OR name LIKE N'%Sub%');

USE ZEN_ZENITH;
SELECT TOP (20) [<BRIEF_COL>], [<SUB_COL>], COUNT(*) AS rows_sharing
FROM dbo.Commitment
GROUP BY [<BRIEF_COL>], [<SUB_COL>]
HAVING COUNT(*) > 1
ORDER BY rows_sharing DESC;