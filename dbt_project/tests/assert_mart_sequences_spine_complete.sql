{#
dbt_project/tests/assert_mart_sequences_spine_complete.sql

Every matrix must run from row 1 to the largest position count without gaps.
#}

{%- set mart_names = [
    'mart_roi_on_margin_left_aligned',
    'mart_roi_on_margin_right_aligned',
    'mart_cumul_net_pnl_left_aligned',
    'mart_cumul_net_pnl_right_aligned',
    'mart_cumul_ret_notional_left_aligned',
    'mart_cumul_ret_notional_right_aligned'
] -%}

WITH per_model AS (
    {%- for name in mart_names %}
    SELECT '{{ name }}' AS model_name, MIN(seq) AS min_seq, MAX(seq) AS max_seq, COUNT(*) AS n
    FROM {{ ref(name) }}
    {%- if not loop.last %}
    UNION ALL
    {%- endif %}
    {%- endfor %}
)

SELECT *
FROM per_model
WHERE COALESCE(min_seq, 0) <> 1
   OR COALESCE(max_seq, -1) <> n
