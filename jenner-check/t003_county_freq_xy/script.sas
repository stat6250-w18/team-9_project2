*******************************************************************************;
* Adapted from STAT6250-01_w18-team-9_project2_data_analysis_by_XY.sas
* and the shared prep logic in
* STAT6250-01_w18-team-9_project2_data_preparation.sas.
*
* The original scripts pull two listing workbooks and one utilization
* workbook over HTTP with PROC HTTP / PROC IMPORT and %include a sibling
* prep file. Both are replaced here with small inline DATALINES blocks
* matching the real HL_listing / SC_listing / SC_data16 column layout (the
* source is CA OSHPD's public facility-level listing and utilization data,
* not individual-level data), and the merge/freq logic from the prep file
* is inlined so the bundle is self-contained.
*
* One fix versus the original: the XY script's final PROC MEANS reads
* "SC_data_analytic_file", a dataset name that the prep file never
* actually creates (it creates SC_data_XY1, which has the same columns the
* PROC MEANS step needs). This looks like a leftover rename in the
* original student script - the reference is corrected here to SC_data_XY1
* so the step runs against the dataset the rest of the script builds.
*******************************************************************************;

proc format;
    value GRO_REV_TOTL_bins
        low-<6662674="Q1 GRO_REV_TOTL"
        6662674-<40383657="Q2 GRO_REV_TOTL"
        40383657-<97329204="Q3 GRO_REV_TOTL"
        97329204-high="Q4 GRO_REV_TOTL"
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
    length FACILITY_NAME $40 CITY $20 COUNTY_NAME $20;
    input OSHPD_ID FACILITY_NAME $ CITY $ COUNTY_NAME $;
    datalines;
900001 MERCY_GENERAL SACRAMENTO SACRAMENTO
900002 VALLEY_COMMUNITY FRESNO FRESNO
900003 BAYSIDE_MEDICAL OAKLAND ALAMEDA
900004 NORTH_COAST_REGIONAL EUREKA HUMBOLDT
900005 CENTRAL_VALLEY_HOSPITAL MODESTO STANISLAUS
900006 SOUTHLAND_HOSPITAL TORRANCE LOS_ANGELES
900007 FOOTHILL_MEDICAL_CENTER REDDING SHASTA
900008 DELTA_GENERAL STOCKTON SAN_JOAQUIN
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
    input OSHPD_ID GRO_REV_TOTL NET_PATIENT_REV_TOTL;
    datalines;
900101 5200000 2100000
900102 1800000 900000
900103 62000000 41000000
900104 900000 400000
900105 15000000 7200000
900106 3300000 1500000
;
run;

* combine HL_listing and SC_listing vertically, same as the prep file;
data HL_SC_Analytic_file;
    length ADDRESS $32.;
    set
        HL_listing_raw_sorted(in=HL_row)
        SC_listing_raw_sorted(in=SC_row)
    ;
    retain COUNTY_NAME;
    by OSHPD_ID;
    if HL_row=1 then
        do;
            data_source="HL_row";
        end;
    else
        do;
            data_source="SC_row";
        end;
run;

proc freq
    data=HL_SC_Analytic_file noprint;
    tables COUNTY_NAME / noprint
    out=county_freq
    ;
run;

proc sort
    data=county_freq
    out=county_freq_sort;
    by descending count;
run;

data SC_data_XY1;
    retain OSHPD_ID FAC_NAME CITY COUNTY_CODE COUNTY_NAME GRO_REV_TOTL NET_PATIENT_REV_TOTL;
    keep OSHPD_ID CITY COUNTY_NAME GRO_REV_TOTL NET_PATIENT_REV_TOTL;
    merge
        SC_listing_raw_sorted
        SC_data16_raw_sorted
    ;
    by OSHPD_ID;
run;

proc sort
    data=SC_data_XY1
    out=SC_data_XY1_temp;
    by descending NET_PATIENT_REV_TOTL;
run;

*******************************************************************************;
* Research Question: top ten counties by combined specialty clinic and
* hospital facility count;
*******************************************************************************;

title1 'Research Question: What are the top ten counties with the largest combined count of hospitals and specialty care facilities?';
proc print
    data=county_freq_sort(obs=10)
    ;
run;
title;

*******************************************************************************;
* Research Question: does net patient revenue predict gross total revenue?;
*******************************************************************************;

title1 'Research Question: Can net patient revenue (SC_16) be used to predict gross total revenue for special care facilities in 2016?';
proc freq
    data=SC_data16_raw_sorted;
    table
        NET_PATIENT_REV_TOTL
        *GRO_REV_TOTL
        /missing norow nocol nopercent
    ;
    format
        GRO_REV_TOTL GRO_REV_TOTL_bins.
        NET_PATIENT_REV_TOTL NET_PATIENT_REV_TOTL_bins.
    ;
run;
title;

*******************************************************************************;
* Research Question: top ten counties by specialty care net patient revenue;
*******************************************************************************;

title1 'Research Question: What are the top ten counties with the highest specialty care total net patient revenue in 2016?';
proc means
    data=SC_data_XY1;
    var NET_PATIENT_REV_TOTL;
run;

proc print
    data=SC_data_XY1_temp(obs=10)
    ;
    id COUNTY_NAME;
    var NET_PATIENT_REV_TOTL;
run;
title;
