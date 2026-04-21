-- DATA CLEANING PROJECT: LAYOFFS DATASET

-- Step 0: Create Database

CREATE DATABASE project_layoffs;
USE project_layoffs;

-- =========================
-- Step 1: Create Staging Table
-- =========================

-- Creating a staging table to preserve raw data

CREATE TABLE layoffs_staging LIKE layoffs;

INSERT INTO layoffs_staging
SELECT * FROM layoffs;

SELECT * FROM layoffs_staging;

-- now when we are data cleaning we usually follow a few steps
 -- 1. Check for duplicates and remove any
 -- 2. Standardize data and fix errors
 -- 3. Look at null Values and See what
 -- 4. remove any columns and rows that are not neccessary -- few days 
 
 
-- =========================
-- Step 2: Remove Duplicates
-- =========================
 
 -- Identifying duplicates using ROW_NUMBER()

SELECT company, industry, total_laid_off, date,
       ROW_NUMBER() OVER (
           PARTITION BY company, industry, total_laid_off, date
       ) AS row_num
FROM layoffs_staging;

-- Checking duplicate rows
SELECT * 
 FROM (
 SELECT  company, industry, total_laid_off,`date` ,
    ROW_NUMBER() OVER ( 
    PARTITION  BY COMPANY, INDUSTRY, TOTAL_LAID_OFF,`date`) AS ROW_NUM 
 FROM LAYOFFS_STAGING 
 )T
WHERE ROW_NUM > 1;

-- LETS CHECK ODA DATA 
SELECT *
FROM  LAYOFFS_STAGING 
WHERE COMPANY ='ODA';

-- These are our real Duplicates

SELECT * 
FROM
    (SELECT company, location, industry,total_laid_off,
    percentage_laid_off, `date`,stage,country ,funds_raised_millions,
         ROW_NUMBER() OVER
             ( PARTITION BY company, location, industry,total_laid_off,
             percentage_laid_off, `date`,stage,country ,funds_raised_millions
			 ) AS row_num
FROM 
     layoffs_staging2
) duplicates
WHERE 
   row_num >1;

select version();

-- these are the 

-- now you may want to write it like this:
WITH delete_cte AS
(
    SELECT * 
    FROM (
        SELECT company, location, industry, total_laid_off,
               percentage_laid_off, `date`, stage, country, funds_raised_millions,
               ROW_NUMBER() OVER (
                   PARTITION BY company, location, industry, total_laid_off,
                   percentage_laid_off, `date`, stage, country, funds_raised_millions
               ) AS row_num
        FROM layoffs_staging
    ) duplicates
    WHERE row_num > 1
)
DELETE FROM delete_cte;

/* one solution, which i think is a good one , is to create a new column
and add those rows numbers in . then delete where row numbers are over 2
then delete that column -- lets do it
*/

ALTER TABLE layoffs_staging
ADD COLUMN row_num INT;

CREATE TABLE `layoffs_staging2` (
`company` text,
`location`text,
`industry`text,
`total_laid_off` INT,
`percentage_laid_off` text,
`date` text,
`stage`text,
`country` text,
`funds_raised_millions` int,
row_num INT
);
 
INSERT INTO `layoffs_staging2`
(`company`,
`location`,
`industry`,
`total_laid_off`,
`percentage_laid_off`,
`date`,
`stage`,
`country`,
`funds_raised_millions`,
`row_num`)
SELECT `company`,
`location`,
`industry`,
`total_laid_off`,
`percentage_laid_off`,
`date`,
`stage`,
`country`,
`funds_raised_millions`,
		ROW_NUMBER() OVER (
			PARTITION BY company, location, industry, total_laid_off,
            percentage_laid_off,`date`, stage, country, funds_raised_millions
			) AS row_num
	FROM 
		layoffs_staging;
        
-- now that we have this we can delete rows were row_num is greater than 2

delete from layoffs_staging2
where row_num>=2;

set SQL_SAFE_UPDATES =0;


-- ============================================================
-- STEP 3: STANDARDIZE DATA
-- ============================================================


select * from layoffs_staging2;

-- if we look at industry it looks like we have some null and empty rows.

SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY industry;

SELECT *
FROM layoffs_staging2
WHERE industry IS NULL OR industry = ''
ORDER BY industry;

-- lets take a look at these
select * from 
layoffs_staging2
where company like 'bally%';

-- nothing wrong here

select * from layoffs_staging2
where company like 'airbnb%';

-- It looks like Airbnb belongs to the travel industry, but this value is not populated here.
-- I assume similar cases exist for other companies.
-- So instead of manual fixes, we update missing values using existing non-null records.
  
  -- Converting blank values to NULL

  update layoffs_staging2 
  set industry = null
  where industry ='';
  
-- Filling missing industry using same company

UPDATE layoffs_staging2 t1
JOIN layoffs_staging2 t2
ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
AND t2.industry IS NOT NULL;
  
-- I also notice the crypto has multiple dIfferent variations
-- we need to standardize crypto naming
  
UPDATE layoffs_staging2
SET industry = 'crypto'
WHERE industry IN ('crypto currency', 'cryptocurrency');

  
-- Check result

SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY industry;

-- ============================================================
-- COUNTRY CLEANING
-- ============================================================

   -- everything loOks good except apparently 
   -- we have some ' United states' and some ' united states.'
   -- with a period at the end, lets standardize this.
   
SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY country;

-- Removing trailing dots
   
UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM country);

   --  This query will succesfully remove any trailing from the country column.
      
-- ============================================================
-- STEP 4: FIX DATE FORMAT
-- ============================================================

SELECT *
FROM layoffs_staging2;
 
-- we can use str to date to update this field

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');
 
-- now we can convert the date type properly 
   -- Handle multiple formats

UPDATE layoffs_staging2
SET `date` =
    CASE
        -- Handle M/D/YYYY or MM/DD/YYYY
        WHEN `date` REGEXP '^[0-9]{1,2}/[0-9]{1,2}/[0-9]{4}$'
            THEN STR_TO_DATE(`date`, '%m/%d/%Y')
 
        -- Handle YYYY-MM-DD 
        WHEN `date` REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN `date`
 
        -- NULL or invalid stays NULL
        ELSE NULL
    END;
 
 
SET SQL_SAFE_UPDATES = 0;
 
SELECT * FROM layoffs_staging2;

-- ============================================================
-- STEP 5: HANDLE MISSING VALUES
-- ============================================================

--  Checking Null Values
 
/*
The null values in total_laid_off, percentage_laid_off, and funds_raised_millions look reasonable.
I chose not to modify them because:
- Missing values cannot be accurately assumed
- Keeping NULLs helps maintain data integrity
- It also makes calculations and analysis easier during EDA
*/


SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL;


SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;


-- Removing rows with no useful layoff information

DELETE FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;

-- Decision:
-- NULL values are retained where necessary to ensure accuracy,
-- while completely unusable records are removed.

-- Dropping helper column
ALTER TABLE layoffs_staging2
DROP COLUMN row_num;

-- ============================================================
-- STEP 6: EXPLORATORY DATA ANALYSIS (EDA)
-- ============================================================
/* 
Here we are just going to explore the data and find trends or patterns or anything interesting like outliers
normally when you start the EDA process you have some idea of what you're looking for
with this info we are just going to look around and see what we find! 3
*/
  
-- Max layoffs
  
SELECT MAX(total_laid_off)
FROM layoffs_staging2;
 
-- Looking at Percentage to see how big these layoffs were

SELECT MAX(percentage_laid_off),  MIN(percentage_laid_off)
FROM layoffs_staging2
WHERE  percentage_laid_off IS NOT NULL;
 
-- Which companies had 1 which is basically 100 percent of they company laid off

SELECT * 
FROM layoffs_staging2
WHERE  percentage_laid_off = 1;

/* 
These are mostly startups it looks like who all went  out of business during this time
if we order by funds_raised_millions we can see, how big some of these companies were 
*/

SELECT *
FROM layoffs_staging2
WHERE  percentage_laid_off = 1
ORDER BY funds_raised_millions DESC;


 -- BritishVolt looks like an EV company, Quibi! 
-- I recognize that company - wow raised like 2 billion 
-- dollars and went under 
 
-- SOMEWHAT TOUGHER AND MOSTLY USING GROUP BY--------------------------------------------------------------------------------------------------

-- Companies with the biggest single DAY Layoff
 
SELECT company, total_laid_off
FROM layoffs_staging
ORDER BY 2 DESC
LIMIT 5;

-- now that's just on a single day
 
-- Companies with the most Total Layoffs

SELECT company, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY company
ORDER BY 2 DESC
LIMIT 10;
 
-- BY Location

SELECT location, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY location
ORDER BY 2 DESC
LIMIT 10;
 
-- By country --
SELECT country, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY country
ORDER BY 2 DESC;
 
 -- By year
SELECT YEAR(date), SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY YEAR(date)
ORDER BY 1 ASC;
 
 -- By industry --
SELECT industry, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY industry
ORDER BY 2 DESC;
 
 -- By stage --
SELECT stage, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY stage
ORDER BY 2 DESC;

-- Top companies per year

WITH company_year AS (
    SELECT company, YEAR(date) AS years,
           SUM(total_laid_off) AS total_laid_off
    FROM layoffs_staging2
    GROUP BY company, YEAR(date)
),
company_year_rank AS (
    SELECT company, years, total_laid_off,
           DENSE_RANK() OVER (
               PARTITION BY years
               ORDER BY total_laid_off DESC
           ) AS ranking
    FROM company_year
)
SELECT company, years, total_laid_off, ranking
FROM company_year_rank
WHERE ranking <= 3
AND years IS NOT NULL
ORDER BY years, total_laid_off DESC;

-- Rolling total of layoffs per month

SELECT SUBSTRING(date,1,7) AS dates,
       SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY dates
ORDER BY dates;

-- now use it in a cte so we can query off of it 
WITH DATE_CTE AS 
(
SELECT SUBSTRING(date,1,7) as dates, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY dates
ORDER BY dates ASC
)
SELECT dates, SUM(total_laid_off) OVER (ORDER BY dates ASC) as rolling_total_layoffs
FROM DATE_CTE
ORDER BY dates ASC;