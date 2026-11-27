# RuralVision AI — Offline-First Diabetic Retinopathy Triage & Last-Mile Eye-Care Coordination

[![Live Demo](https://img.shields.io/badge/Live_Interactive_Portal-Launch_Now-0F766E?style=for-the-badge)](https://balashajinithajanshiya47.github.io/Rural-vision-AI/)
[![Stage](https://img.shields.io/badge/Stage-Research_Prototype_(Non--Autonomous)-D97706?style=for-the-badge)](#clinical-governance--disclosures)
[![ABDM FHIR R4](https://img.shields.io/badge/ABDM_FHIR_R4-v6.5.0_Schema_Prototype-0369A1?style=for-the-badge)](#interoperability--privacy-by-design)

> **Turning positive rural retinal screens into completed hospital visits.**
> RuralVision AI unites calibrated diabetic retinopathy (DR) triage, real-time image quality gating, ASHA dropout rescue, hospital surge load-balancing, privacy-safe community transport pooling, and offline-first ABDM FHIR R4 interoperability.

🔗 **Try the Live Interactive Coordination Portal:** **[https://balashajinithajanshiya47.github.io/Rural-vision-AI/](https://balashajinithajanshiya47.github.io/Rural-vision-AI/)**

---

## Why RuralVision AI?

India has **101 million adults living with diabetes** *(ICMR-INDIAB, 2023)*, yet **89.9%** of known diabetic adults (aged ≥50) have never had a retinal exam and only **13.6%** of sight-threatening DR cases receive laser treatment *(National DR Survey 2015–19, AIIMS/NPCBVI)*.

Standalone retinal AI models solve detection, but rural patients still fall through the **post-screening referral cliff**—paper slips go cold, public eye units overflow, and unpooled rural travel costs block treatment. RuralVision AI is built specifically to close that last-mile loop at Primary Health Centres (PHCs).

---

## Platform Overview (4-Pillar Architecture)

![RuralVision AI Command Centre](assets/Cordination_evidence.jpeg)

| Pillar | Capabilities Implemented in Prototype |
| :--- | :--- |
| **1. Clinical AI & 2-Field Protocol** | Bilateral 5-class DR triage, Grad-CAM retinal attention overlays, real-time image quality gating, and RSSDI–VRSI / VISION 2020 India secondary OCT flags (2D fundus cannot exclude DME). |
| **2. AI Trust & Site Governance** | Post-hoc temperature scaling ($T = 1.6829$), automatic uncertainty escalation (`<55%` confidence or `<12%` inter-class margin → manual ophthalmologist review), and per-camera Site Acceptance gates. |
| **3. Last-Mile Care Navigation** | Transparent `0–100` ASHA dropout rescue queue, Tamil & English voice guidance, hospital capacity bottleneck detection with surge diversion, and zero-PII community shuttle pooling. |
| **4. Offline-First & ABDM Network** | Zero-internet camp queue with retry recovery & deduplication, salted zero-PII QR tokens, and ABDM FHIR R4 (`v6.5.0`) `DocumentBundle` JSON export. |

---

## Held-Out Validation & Calibration Proof (`N = 208`)

All clinical triage and calibration metrics are reported on a strictly held-out test split (`N = 208`), with temperature scaling and quality-gate thresholds fitted strictly on a separate validation split (`N = 208`).

| Evaluation Dimension | Result (Held-Out Test, `N = 208`) | Disclosure / Scope |
| :--- | :--- | :--- |
| **Referable DR Sensitivity** *(Grade ≥ 2)* | **91.5%** (`108/118`) | 95% Wilson CI: `85.1%–95.3%` |
| **Referable DR Specificity** *(Grade ≤ 1)* | **83.3%** (`75/90`) | 95% Wilson CI: `74.3%–89.6%` |
| **5-Class Exact-Grade Accuracy** | **57.7%** | Reported separately from binary referable triage |
| **Probability Calibration (ECE)** | **18.15% → 7.68%** | Temperature scalar `T = 1.6829` fitted on Validation (`N = 208`) |
| **Uncertainty Escalation Gate** | **`<55%` conf / `<12%` margin** | Automatically mandates ophthalmologist grading |
| **Image Quality Gate Stress Test** | **97.1%** clean pass \| **100%** blur \| **97.6%** dark \| **98.6%** glare rejected | Synthetic degradation benchmark (calibrated on Val `N = 208`, tested on Test `N = 208`) |

<p align="center">
  <img src="assets/ai_safety_passport.jpeg" alt="AI Trust and Safety Passport" width="49%" />
  <img src="assets/calibration_reliability_benchmark.jpeg" alt="Held-Out Calibration Reliability Benchmark" width="49%" />
</p>

---

## Interactive Web Portal & Live Prototype Screens

Launch the [live browser portal](https://balashajinithajanshiya47.github.io/Rural-vision-AI/) to test:
1. **ASHA Companion & Rescue Queue:** Filter high-rescue patients, update closure stages, and trigger **Tamil (`ta-IN`) / English** browser audio instructions.
2. **Hospital Capacity & Bottlenecks:** Click **Simulate Urgent Referral Surge (+3 RED Cases)** to watch overflow detection at *Govt. Tirunelveli Medical College Hospital* (`14/12 slots`) automatically recommend diversion to *Aravind Eye Hospital* (`14/20 slots`).
3. **Privacy-Safe Transport Pooling:** Inspect grouped shuttle manifests where DR severity, retinal scans, HbA1c, and medical history are stripped before reaching drivers.
4. **Impact, Evidence & Sync Audit:** Compare **Observed Camp Metrics** vs. **Assumption-Based Modeled Economics**, inspect the offline sync retry log, and download the **ABDM FHIR R4 Prototype JSON**.
5. **Clinical AI & Validation Proof:** Review the live MATLAB PHC app, portable QR referral slip, and Safety Passport.

<p align="center">
  <img src="assets/ui_demo.jpeg" alt="Live MATLAB PHC Screening App" width="49%" />
  <img src="assets/coordination_capacity.jpeg" alt="Hospital Capacity Surge Diversion" width="49%" />
</p>

<details>
<summary><b>View More Screens (ASHA Rescue Queue, Offline QR Referral Slip, Transport Pooling & Experimental V2.0 R&D)</b></summary>
<br>
<p align="center">
  <img src="assets/coordination_asha.jpeg" alt="ASHA Dropout Rescue Queue" width="49%" />
  <img src="assets/transport_pooling.jpeg" alt="Privacy-Safe Community Transport Pooling" width="49%" />
</p>
<p align="center">
  <img src="assets/referral_slip.jpeg" alt="Offline Portable Referral Slip" width="42%" />
  <img src="assets/Glaucoma_vCDR.jpeg" alt="Experimental Optic-Disc Screening Module (Unvalidated)" width="54%" />
</p>
<p><i>Note: The optic-disc (vCDR) screening module shown above is an <b>unvalidated V2.0 R&D prototype</b> excluded from core DR triage claims; full-resolution fundus validation is scheduled for Phase 1–2.</i></p>
</details>

---

## Interoperability & Privacy by Design

* **ABDM FHIR R4 (`v6.5.0`):** Exports structured `DocumentBundle` JSON (`Composition`, `DiagnosticReportImaging`, SNOMED CT `Condition`, `CarePlan`) using NRCeS profiles *(Status: `PROTOTYPE-SANDBOX-PENDING` — not production ABDM certified)*.
* **DPDP-Aligned Architecture:** Designed around data minimization, salted zero-PII sync/QR tokens (`RVAI-PRIV|REF:...|AUTH:HUB-PIN`), and itemized bilingual Tamil/English consent *(not yet legally audited)*.

---

## Repository Structure

```text
Rural-vision-AI/
├── index.html          # Single-file interactive Coordination Portal & Validation Proof (GitHub Pages)
├── src/
│   ├── main.m          # Core MATLAB bilateral DR screening, Grad-CAM & referral UI
│   └── ablation_study.m# Model evaluation & ablation experiments
└── assets/             # Command Centre, Portal, Safety Passport, Calibration & UI visual proofs
```

---

## Clinical Governance & Disclosures

* **Intended Use:** Human-in-the-loop primary screening triage and care-coordination aid. **Not an autonomous diagnostic device** and not yet CDSCO/FDA cleared.
* **Limitations:** Current evaluation uses an image-level public benchmark split (`224×224`). Prospective multi-site rural PHC validation with patient-level grouping, multi-grader adjudication (Cohen's κ), and external handheld fundus cameras is scheduled for Phase 1.
* **Demo Data:** All camp patient rosters, hospital capacities, and health-economics estimates in the interactive web portal use synthetic demonstration cohorts and assumption-based unit economics pending district pilot validation.

---

*Built for **IIT Guwahati Startup Expo 2027** • Team RuralVision AI*
