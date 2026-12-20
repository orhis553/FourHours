# Meter data and attribution

Ausgrid, *Solar home electricity data*, half-hour records for 300 solar homes from 1 July 2010 to 30 June 2013, original data notes dated 22 August 2014. [Archive maintained by Pierre Haessig](https://pierreh.eu/ausgrid-solar-data/) · [Original data licence as identified in the archive](https://creativecommons.org/licenses/by/3.0/au/).

The archive is retrieved on demand. The complete ZIP is pinned by SHA-256 to `5a766f52b6c8b3b72730380f4422e478934bc94640a4b089dd0e0e3c055c5d82`. The input CSVs and postcodes are excluded from the repository. No external service receives meter traces during policy operation.

Each record reports energy, in kWh, for a half hour **ending** at its column label. The 00:30 column covers 00:00 to 00:30. The final 00:00 column closes that day. Preserve the supplier's 48-slot local meter day. The CSV date format and row-quality schema change after the first year.

* GC is general consumption. GG is gross PV generation. They are separate positive readings. Net AC energy is GC minus GG.
* Separately metered controlled load (CL) is outside the backup bus. CL is used only to check the supplier's whole-house annual means. Missing CL rows contribute zero to that audit.
* The first year has no quality column and is described by Ausgrid as actual readings. For later years any nonempty primary row flag or missing primary row excludes the home from the strict cohort. The larger sensitivity cohort requires all primary rows and admits supplier substitutions.
* The site is modeled as a counterfactual net-billed home with storage. The original tariff, critical circuits, battery operation and outage timestamps were not measured here.

The source sample excludes some extremes of first-year consumption and generation. The study describes this panel. It cannot establish population or field performance.
