*******************************************************************************;
* Adapted from STAT6250-01_w18-team-9_project2_data_analysis_by_TT.sas
* and the shared prep logic in
* STAT6250-01_w18-team-9_project2_data_preparation.sas.
*
* The original scripts pull two years of specialty-clinic utilization
* workbooks over HTTP with PROC HTTP / PROC IMPORT and %include a sibling
* prep file. Both are replaced here with small inline DATALINES blocks
* matching the real SC_data15 / SC_data16 column layout (the source is CA
* OSHPD's public facility-level utilization data, not individual-level
* data), and the merge/diff logic from the prep file is inlined so the
* bundle is self-contained. The PROC steps and research-question logic
* below are otherwise unchanged from the TT script.
*******************************************************************************;

proc format;
    value GRO_REV_TOTL_bins
        low-<6662674="Q1 GRO_REV_TOTL"
        6662674-<40383657="Q2 GRO_REV_TOTL"
        40383657-<97329204="Q3 GRO_REV_TOTL"
        97329204-high="Q4 GRO_REV_TOTL"
    ;
    value NET_FRM_OPER_bins
        low-100170="Q1 NET_FRM_OPER"
        100170-<690879="Q2 NET_FRM_OPER"
        690879-<1369635="Q3 NET_FRM_OPER"
        1369635-high="Q4 NET_FRM_OPER"
    ;
run;

* mock stand-in for SC_data15_raw (specialty clinic utilization/financials
  for 2015), same columns as the real OSHPD utilization workbook;
data SC_data15_raw_sorted;
    length FAC_NAME $40 FAC_CITY $20;
    input OSHPD_ID FAC_NAME $ FAC_CITY $ GRO_REV_TOTL NET_FRM_OPER;
    datalines;
900101 SACRAMENTO_DIALYSIS_CENTER SACRAMENTO 4800000 195000
900102 FRESNO_FAMILY_CLINIC FRESNO 1750000 52000
900103 BAY_AREA_DIALYSIS OAKLAND 58000000 1600000
900104 LA_SURGERY_CENTER TORRANCE 950000 15000
900105 LA_WESTSIDE_CLINIC LOS_ANGELES 14200000 705000
900106 STOCKTON_DIALYSIS STOCKTON 3100000 60000
;
run;

* mock stand-in for SC_data16_raw (specialty clinic utilization/financials
  for 2016), same columns as the real OSHPD utilization workbook;
data SC_data16_raw_sorted;
    length FAC_NAME $40 FAC_CITY $20;
    input OSHPD_ID FAC_NAME $ FAC_CITY $ GRO_REV_TOTL REV_OPER_TOTL EXP_OPER_TOTL NET_FRM_OPER;
    datalines;
900101 SACRAMENTO_DIALYSIS_CENTER SACRAMENTO 5200000 5200000 4990000 210000
900102 FRESNO_FAMILY_CLINIC FRESNO 1800000 1800000 1760000 40000
900103 BAY_AREA_DIALYSIS OAKLAND 62000000 62000000 60550000 1450000
900104 LA_SURGERY_CENTER TORRANCE 900000 900000 920000 -20000
900105 LA_WESTSIDE_CLINIC LOS_ANGELES 15000000 15000000 14310000 690000
900106 STOCKTON_DIALYSIS STOCKTON 3300000 3300000 3212000 88000
;
run;

data SC16_analytic_file;
    retain OSHPD_ID FAC_NAME FAC_CITY GRO_REV_TOTL REV_OPER_TOTL EXP_OPER_TOTL NET_FRM_OPER;
    keep OSHPD_ID FAC_NAME FAC_CITY GRO_REV_TOTL REV_OPER_TOTL EXP_OPER_TOTL NET_FRM_OPER;
    set SC_data16_raw_sorted;
run;

data SC_analytic_file_TT1;
    retain OSHPD_ID FAC_NAME FAC_CITY REV_OPER_TOTL EXP_OPER_TOTL PROFIT_DIFFERENCES_1516;
    keep OSHPD_ID FAC_NAME FAC_CITY PROFIT_DIFFERENCES_1516;
    merge
        SC_data15_raw_sorted(rename=(NET_FRM_OPER=PROFIT15))
        SC_data16_raw_sorted(rename=(NET_FRM_OPER=PROFIT16))
    ;
    by OSHPD_ID;
    if not(missing(PROFIT15)) and not(missing(PROFIT16));
    PROFIT_DIFFERENCES_1516 = PROFIT16 - PROFIT15;
    if not(missing(OSHPD_ID)) and not(missing(PROFIT_DIFFERENCES_1516));
run;

data SC_analytic_file_TT2;
    retain OSHPD_ID FAC_NAME FAC_CITY Gross_Patient_Revenue_Diff_1516;
    keep OSHPD_ID FAC_NAME FAC_CITY Gross_Patient_Revenue_Diff_1516;
    merge
        SC_data15_raw_sorted(rename=(GRO_REV_TOTL=REVENUE15))
        SC_data16_raw_sorted(rename=(GRO_REV_TOTL=REVENUE16))
    ;
    by OSHPD_ID;
    if not(missing(REVENUE15)) and not(missing(REVENUE16));
    Gross_Patient_Revenue_Diff_1516 = REVENUE16 - REVENUE15;
    if not(missing(OSHPD_ID)) and not(missing(Gross_Patient_Revenue_Diff_1516));
run;

proc sort data=SC_analytic_file_TT1 out=SC_analytic_file_TT1_print;
    by descending PROFIT_DIFFERENCES_1516;
run;

proc sort data=SC_analytic_file_TT2 out=SC_analytic_file_TT2_print;
    by descending Gross_Patient_Revenue_Diff_1516;
run;

*******************************************************************************;
* Research Question 1: which specialty care clinics saw a profit decrease
* between 2015 and 2016?;
*******************************************************************************;

title1 'Research Question 1: Which Specialty Care Clinics experienced a decrease (negative NET_FRM_OPER) between 2015 and 2016?';
proc print
    data=SC_analytic_file_TT1_print
    ;
    id FAC_NAME FAC_CITY;
    var PROFIT_DIFFERENCES_1516;
    where PROFIT_DIFFERENCES_1516 < 0;
run;
title;

*******************************************************************************;
* Research Question 2: top ten specialty care clinics by revenue increase;
*******************************************************************************;

title1 'Research Question 2: What are the top ten Specialty Care clinics that experienced the biggest increase in GRO_REV_TOTL between 2015 and 2016?';
proc print
    data=SC_analytic_file_TT2_print(obs=10)
   ;
   id FAC_NAME FAC_CITY;
   var Gross_Patient_Revenue_Diff_1516;
run;
title;

*******************************************************************************;
* Research Question 3: does revenue predict profit/loss?;
*******************************************************************************;

title1 'Research Question 3: Can GRO_REV_TOTL (revenue) be used to predict a decrease or loss of NET_FRM_OPER (profit)?';
proc univariate
    noprint
    data=SC16_analytic_file;
    histogram GRO_REV_TOTL;
    histogram NET_FRM_OPER;
run;

proc freq
    data=SC16_analytic_file
    ;
    table
        GRO_REV_TOTL
        *NET_FRM_OPER
        / missing norow nocol nopercent
    ;
    title 'Patient Revenue vs. Profit';
    where not(missing(NET_FRM_OPER));
    format
        GRO_REV_TOTL GRO_REV_TOTL_bins.
        NET_FRM_OPER NET_FRM_OPER_bins.
    ;
    label
        GRO_REV_TOTL="Gross Patient Revenue - REVENUE"
        NET_FRM_OPER="Net From Operation - PROFIT"
    ;
run;

proc corr
    data=SC16_analytic_file;
    var GRO_REV_TOTL;
    with NET_FRM_OPER;
run;

title;
