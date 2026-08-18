*******************************************************************************;
* Adapted from STAT6250-01_w18-team-9_project2_data_analysis_by_LS.sas
* and the shared prep logic in
* STAT6250-01_w18-team-9_project2_data_preparation.sas.
*
* The original scripts pull four workbooks over HTTP with PROC HTTP /
* PROC IMPORT and %include a sibling file from a path resolved via
* SAS_EXECFILEPATH. Both are replaced here with small inline DATALINES
* blocks matching the real HL_listing / SC_listing column layout (the
* original data is CA OSHPD's public facility-level listing, not
* individual-level data) and the two data steps are inlined so the
* bundle is self-contained. The three PROC steps below and their
* research-question logic are otherwise unchanged from the LS script.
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
    value NET_PATIENT_REV_TOTL_bins
        low-<2959614="Q1 Patient"
        2959614-<4874814="Q2 Patient"
        4874814-<6477886="Q3 Patient"
        6477886-high="Q4 Patient"
    ;
run;

* mock stand-in for HL_listing_raw (hospitals), same columns as the real
  OSHPD Hospital Listing workbook;
data HL_listing_raw_sorted;
    length FACILITY_NAME $40 CITY $20 COUNTY_NAME $20 FACILITY_STATUS_DESC $10;
    input OSHPD_ID FACILITY_NAME $ CITY $ COUNTY_NAME $ TOTAL_BEDS FACILITY_STATUS_DESC $;
    datalines;
900001 MERCY_GENERAL SACRAMENTO SACRAMENTO 180 Open
900002 VALLEY_COMMUNITY FRESNO FRESNO 90 Open
900003 BAYSIDE_MEDICAL OAKLAND ALAMEDA 220 Open
900004 NORTH_COAST_REGIONAL EUREKA HUMBOLDT 60 Open
900005 CENTRAL_VALLEY_HOSPITAL MODESTO STANISLAUS 130 Open
900006 SOUTHLAND_HOSPITAL TORRANCE LOS_ANGELES 310 Open
900007 FOOTHILL_MEDICAL_CENTER REDDING SHASTA 75 Open
900008 DELTA_GENERAL STOCKTON SAN_JOAQUIN 150 Open
;
run;

* mock stand-in for SC_listing_raw (specialty clinics), same columns as the
  real OSHPD Specialty Clinic Listing workbook;
data SC_listing_raw_sorted;
    length FACILITY_NAME $40 CITY $20 COUNTY_NAME $20;
    input OSHPD_ID FACILITY_NAME $ CITY $ COUNTY_NAME $;
    datalines;
900101 SACRAMENTO_DIALYSIS_CENTER SACRAMENTO SACRAMENTO
900102 FRESNO_FAMILY_CLINIC FRESNO FRESNO
900103 BAY_AREA_DIALYSIS OAKLAND ALAMEDA
900104 LA_SURGERY_CENTER TORRANCE LOS_ANGELES
900105 LA_WESTSIDE_CLINIC LOS_ANGELES LOS_ANGELES
900106 STOCKTON_DIALYSIS STOCKTON SAN_JOAQUIN
;
run;

* mock stand-in for SC_data16_raw (specialty clinic utilization/financials
  for 2016), same columns as the real OSHPD utilization workbook;
data SC_data16_raw_sorted;
    input OSHPD_ID GRO_REV_TOTL NET_PATIENT_REV_TOTL NET_FRM_OPER;
    datalines;
900101 5200000 2100000 210000
900102 1800000 900000 40000
900103 62000000 41000000 1450000
900104 900000 400000 -20000
900105 15000000 7200000 690000
900106 3300000 1500000 88000
;
run;

* replicate the LS prep-file merges: county distribution counts, mean beds
  by county, and the SC listing/financials merge;

proc sort data=HL_listing_raw_sorted; by COUNTY_NAME; run;

data work1;
    set HL_listing_raw_sorted(drop=OSHPD_ID FACILITY_NAME CITY);
    by COUNTY_NAME;
    if first.COUNTY_NAME then
        NUMBER_HL=0;
        NUMBER_HL+1;
    if last.COUNTY_NAME then
        output;
run;

proc sort data=SC_listing_raw_sorted; by COUNTY_NAME; run;

data work2;
    set SC_listing_raw_sorted(drop=OSHPD_ID FACILITY_NAME CITY);
    by COUNTY_NAME;
    if first.COUNTY_NAME then
        NUMBER_SC=0;
        NUMBER_SC+1;
    if last.COUNTY_NAME then
        output;
run;

data distribution_LS;
    retain COUNTY_NAME NUMBER_HL NUMBER_SC;
    keep COUNTY_NAME NUMBER_HL NUMBER_SC;
    merge work1 work2;
    by COUNTY_NAME;
run;

proc means
        mean
        noprint
        data=HL_listing_raw_sorted
    ;
    class COUNTY_NAME;
    var TOTAL_BEDS;
    output out=HL_listing_raw_sorted_temp_LS;
run;

proc sort data=HL_listing_raw_sorted_temp_LS(WHERE=(_STAT_="MEAN"));
    by descending TOTAL_BEDS;
run;

proc sort data=SC_listing_raw_sorted; by OSHPD_ID; run;

data SC_data_XY1;
    retain OSHPD_ID FAC_NAME CITY COUNTY_CODE COUNTY_NAME GRO_REV_TOTL NET_PATIENT_REV_TOTL;
    keep OSHPD_ID CITY COUNTY_NAME GRO_REV_TOTL NET_PATIENT_REV_TOTL;
    merge SC_listing_raw_sorted SC_data16_raw_sorted;
    by OSHPD_ID;
run;

*******************************************************************************;
* Research Question: distribution of hospitals and specialty clinics by county;
*******************************************************************************;

title1 'Research Question: What is the distribution of hospital and specialty care clinics for each county in California?';
proc print
    data=distribution_LS;
run;
title;

*******************************************************************************;
* Research Question: top counties by mean hospital bed count;
*******************************************************************************;

title1 'Research Question: What are the top counties with the highest mean value of scale for hospitals using the TOTAL_BEDS column?';
proc print
    noobs
    data=HL_listing_raw_sorted_temp_LS(obs=10)
    ;
    id COUNTY_NAME;
    var TOTAL_BEDS;
run;
title;

*******************************************************************************;
* Research Question: mean net patient revenue for specialty clinics by county;
*******************************************************************************;

title1 'Research Question: What is the mean value of net patient revenue for special clinics by county?';
proc means
        mean
        range
        max
        min
        maxdec=1
        data=SC_data_XY1
    ;
    class COUNTY_NAME;
    var NET_PATIENT_REV_TOTL;
    output out=SC_data_LS;
run;
title;
