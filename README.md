USE ZEN_ZENITH;
SELECT name FROM sys.columns
WHERE object_id = OBJECT_ID(N'dbo.Commitment')
  AND (name LIKE N'%Brief%' OR name LIKE N'%Sub%');