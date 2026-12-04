-- Run in a SQL notebook or SQL editor once. This creates this lab's own namespace.
CREATE SCHEMA IF NOT EXISTS dbw_sales_iman01.education_sql_lab;

-- A volume holds input files. The pipeline outputs live alongside it in the schema.
CREATE VOLUME IF NOT EXISTS dbw_sales_iman01.education_sql_lab.incoming;
