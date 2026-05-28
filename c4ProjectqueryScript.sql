-- Task1 
-- Identify duplicate Order_ID records.
SELECT 
    Order_ID, COUNT(*) AS duplicate_count
FROM
    orders
GROUP BY Order_ID
HAVING COUNT(*) > 1;

-- delete duplicates Order_ID
DELETE FROM orders
WHERE Order_ID IN (
    SELECT Order_ID
    FROM (
        SELECT Order_ID,
               ROW_NUMBER() OVER (PARTITION BY Order_ID ORDER BY Order_ID) AS rn
        FROM orders
    ) t
    WHERE rn > 1
);


-- Replace null Traffic_Delay_Min with the average delay for that route.
SELECT *
FROM routes
WHERE Traffic_Delay_Min IS NULL;

UPDATE routes r
SET Traffic_Delay_Min = (
    SELECT avg_delay
    FROM (
        SELECT AVG(Traffic_Delay_Min) AS avg_delay
        FROM routes
    ) AS temp
)
WHERE Traffic_Delay_Min IS NULL;


Select Order_Date,Expected_Delivery_Date,Actual_Delivery_Date from orders;
describe orders;



ALTER TABLE orders
MODIFY Order_Date DATE,
MODIFY Expected_Delivery_Date DATE,
MODIFY Actual_Delivery_Date DATE;



-- Convert all date columns into YYYY-MM-DD format
UPDATE orders 
SET 
    Order_Date = DATE_FORMAT(STR_TO_DATE(Order_Date, '%Y-%m-%d'),
            '%Y-%m-%d'),
    Expected_Delivery_Date = DATE_FORMAT(STR_TO_DATE(Expected_Delivery_Date, '%Y-%m-%d'),
            '%Y-%m-%d'),
    Actual_Delivery_Date = DATE_FORMAT(STR_TO_DATE(Actual_Delivery_Date, '%Y-%m-%d'),
            '%Y-%m-%d');


-- Ensure that no Actual_Delivery_Date is before Order_Date
SELECT 
Order_ID,
Order_Date,
Actual_Delivery_Date,
CASE
    WHEN Actual_Delivery_Date < Order_Date THEN 'Invalid Delivery'
    ELSE 'Valid Delivery'
END AS Delivery_Status
FROM orders;

-- Delivery Delay Analysis
-- Calculate Delivery Delay (in Days)
SELECT 
Order_ID,
Route_ID,
DATEDIFF(Actual_Delivery_Date, Expected_Delivery_Date) AS Delay_Days
FROM orders;

-- Top 10 Delayed Routes (Average Delay)
SELECT 
Route_ID,
AVG(DATEDIFF(Actual_Delivery_Date, Expected_Delivery_Date)) AS Avg_Delay
FROM orders
GROUP BY Route_ID
ORDER BY Avg_Delay DESC
LIMIT 10;


-- Rank Orders by Delay within Each Warehouse
SELECT 
Order_ID,
Warehouse_ID,
Route_ID,
DATEDIFF(Actual_Delivery_Date, Expected_Delivery_Date) AS Delay_Days,
RANK() OVER(
PARTITION BY Warehouse_ID
ORDER BY DATEDIFF(Actual_Delivery_Date, Expected_Delivery_Date) DESC
) AS Delay_Rank
FROM orders;


-- Task 3: Route Optimization Insight ,Average Delivery Time per Route
SELECT 
Route_ID,
AVG(DATEDIFF(Actual_Delivery_Date, Order_Date)) AS Avg_Delivery_Time
FROM orders
GROUP BY Route_ID;

-- Average Traffic Delay per Route
SELECT 
Route_ID,
AVG(Traffic_Delay_Min) AS Avg_Traffic_Delay
FROM routes
GROUP BY Route_ID;


-- Distance to time efficiency ratio
SELECT 
Route_ID,
Distance_KM,
Average_Travel_Time_Min,
Distance_KM / Average_Travel_Time_Min AS Efficiency_Ratio
FROM routes;

-- Identify 3 Routes with Worst Efficiency Ratio
SELECT 
Route_ID,
Distance_KM,
Average_Travel_Time_Min,
Distance_KM / Average_Travel_Time_Min AS Efficiency_Ratio
FROM routes
ORDER BY Efficiency_Ratio ASC
LIMIT 3;


-- Find Routes with More Than 20% Delayed Shipments
SELECT 
Route_ID,
COUNT(*) AS Total_Orders,
SUM(CASE 
        WHEN Actual_Delivery_Date > Expected_Delivery_Date 
        THEN 1 
        ELSE 0 
    END) AS Delayed_Orders,
ROUND(
SUM(CASE 
        WHEN Actual_Delivery_Date > Expected_Delivery_Date 
        THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*),2
) AS Delay_Percentage
FROM orders
GROUP BY Route_ID
HAVING Delay_Percentage > 20;


-- Recommend routes
SELECT 
r.Route_ID,
r.Distance_KM,
r.Average_Travel_Time_Min,
r.Distance_KM / r.Average_Travel_Time_Min AS Efficiency_Ratio,
COUNT(o.Order_ID) AS Total_Orders,
SUM(CASE 
        WHEN o.Actual_Delivery_Date > o.Expected_Delivery_Date 
        THEN 1 ELSE 0 
    END) * 100.0 / COUNT(o.Order_ID) AS Delay_Percentage
FROM routes r
JOIN orders o
ON r.Route_ID = o.Route_ID
GROUP BY 
r.Route_ID,
r.Distance_KM,
r.Average_Travel_Time_Min
HAVING Delay_Percentage > 20
ORDER BY Efficiency_Ratio ASC;



-- Top 3 Warehouses with Highest Average Processing Time
SELECT 
Warehouse_ID,
Processing_Time_Min
FROM warehouses
ORDER BY Processing_Time_Min DESC
LIMIT 3;


-- Total vs Delayed Shipments per Warehouse
SELECT 
o.Warehouse_ID,
COUNT(o.Order_ID) AS Total_Shipments,
SUM(CASE 
        WHEN o.Actual_Delivery_Date > o.Expected_Delivery_Date 
        THEN 1 ELSE 0 
    END) AS Delayed_Shipments
FROM orders o
GROUP BY o.Warehouse_ID;




-- Bottleneck Warehouses (Using CTE)
WITH global_avg AS (
    SELECT AVG(Processing_Time_Min) AS Global_Avg_Time
    FROM warehouses
)
SELECT 
w.Warehouse_ID,
w.Processing_Time_Min
FROM warehouses w, global_avg g
WHERE w.Processing_Time_Min > g.Global_Avg_Time;



-- Rank Warehouses by On-Time Delivery % 
SELECT
Warehouse_ID,
COUNT(*) AS Total_Orders,
SUM(CASE 
        WHEN Actual_Delivery_Date <= Expected_Delivery_Date 
        THEN 1 ELSE 0 
    END) * 100.0 / COUNT(*) AS OnTime_Percentage,
RANK() OVER(
    ORDER BY 
    SUM(CASE 
            WHEN Actual_Delivery_Date <= Expected_Delivery_Date 
            THEN 1 ELSE 0 
        END) * 100.0 / COUNT(*) DESC
) AS Rank_OnTime
FROM orders
GROUP BY Warehouse_ID;


-- Rank Agents
SELECT 
Agent_ID,
Route_ID,
On_Time_Percentage,
RANK() OVER(
    PARTITION BY Route_ID
    ORDER BY On_Time_Percentage DESC
) AS Rank_Per_Route
FROM deliveryagents;




-- Agents with on-time%<80%
SELECT 
Agent_ID,
Route_ID,
On_Time_Percentage
FROM deliveryagents
WHERE On_Time_Percentage < 80;



SELECT 'Top 5 Agents' AS Category, AVG(Avg_Speed_KM_HR) AS Avg_Speed
FROM (
    SELECT *
    FROM deliveryagents
    ORDER BY On_Time_Percentage DESC
    LIMIT 5
) t
UNION ALL
SELECT 'Bottom 5 Agents', AVG(Avg_Speed_KM_HR)
FROM (
    SELECT *
    FROM deliveryagents
    ORDER BY On_Time_Percentage ASC
    LIMIT 5
) b;



-- For each order, list the last checkpoint and time
SELECT 
Order_ID,
Checkpoint,
Checkpoint_Time
FROM (
    SELECT 
    Order_ID,
    Checkpoint,
    Checkpoint_Time,
    ROW_NUMBER() OVER(
        PARTITION BY Order_ID 
        ORDER BY Checkpoint_Time DESC
    ) AS rn
    FROM shipment_tracking
) t
WHERE rn = 1;



-- Most Common Delay Reasons
SELECT 
Delay_Reason,
COUNT(*) AS Frequency
FROM shipment_tracking
WHERE Delay_Reason IS NOT NULL
AND Delay_Reason <> 'None'
GROUP BY Delay_Reason
ORDER BY Frequency DESC;

-- Orders with > 2 Delayed Checkpoints
SELECT 
Order_ID,
COUNT(*) AS Delay_Count
FROM shipment_tracking
WHERE Delay_Reason IS NOT NULL
AND Delay_Reason <> 'None'
GROUP BY Order_ID
HAVING COUNT(*) > 2;


-- Average Delivery Delay per Region (Start_Location)
SELECT 
r.Start_Location,
AVG(DATEDIFF(o.Actual_Delivery_Date, o.Expected_Delivery_Date)) AS Avg_Delay_Days
FROM orders o
JOIN routes r
ON o.Route_ID = r.Route_ID
GROUP BY r.Start_Location;


-- On-Time Delivery % (Overall)
SELECT 
SUM(CASE 
        WHEN Actual_Delivery_Date <= Expected_Delivery_Date 
        THEN 1 ELSE 0 
    END) * 100.0 / COUNT(*) AS OnTime_Percentage
FROM orders;


SELECT 
Route_ID,
Traffic_Delay_Min
FROM routes;