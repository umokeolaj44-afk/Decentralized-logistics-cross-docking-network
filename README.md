# Decentralized Logistics Cross-Docking Network

## Overview

This project implements a decentralized logistics coordination network focused on cross-docking operations. Cross-docking consolidates inbound shipments from multiple origins and routes them directly to outbound destinations with minimal storage time. The goal is to optimize utilization of cross-dock facilities, reduce handling, and improve overall network efficiency.

The target market for cross-docking optimization is estimated around $50B. Efficient cross-docking can reduce manual handling by up to 40% and significantly cut transportation and warehousing costs.

## Real-life example

Imagine a logistics network with 100 cross-dock facilities and hundreds of carriers. Shipments from many suppliers are consolidated, re-sorted, and dispatched to retailers and regional hubs. By coordinating routes, dock doors, time windows, and facility utilization on-chain, the network can reduce total logistics costs by ~20% while maintaining high service levels.

This project models that scenario, where the blockchain acts as a shared coordination and settlement layer between independent logistics actors.

## Architecture

This Clarinet project is organized as a standard Clarity workspace:

- `Clarinet.toml` – Clarinet project configuration
- `contracts/` – Clarity smart contracts for the system
- `settings/` – network settings for different environments
- `tests/` – test scaffolding
- `package.json` / `tsconfig.json` – JavaScript tooling configuration for tests and scripts

All business logic for cross-docking lives in Clarity contracts under `contracts/`. Each contract is designed to be self-contained (no traits and no cross-contract calls) and focuses on a specific responsibility.

## Core contract: `cross-dock-coordinator`

The `cross-dock-coordinator` contract is responsible for:

- **Shipment lifecycle tracking** – registering new shipments, updating their status as they move through the network, and recording key events (arrival, cross-dock, departure, delivery).
- **Facility utilization** – keeping track of cross-dock facilities, their capacity, and utilization metrics over time.
- **Route and dock assignments** – assigning shipments to a specific facility and time window, and recording the planned vs. actual dock events.
- **Inter-facility settlement** – tracking balances between facilities or operators, based on how much work each facility performs for others.

### Data model (high level)

At a high level, the `cross-dock-coordinator` contract will maintain:

- A registry of facilities with metadata (identifier, operator, capacity metrics).
- A registry of shipments with basic attributes (origin, destination, weight/units, current facility, status).
- Time-windowed utilization counters per facility (e.g., number of shipments handled per time slot).
- Simple settlement balances between facility operators, derived from shipments processed.

### Main workflows

1. **Register facility** – A principal representing a facility operator can register a new facility with capacity information.
2. **Register shipment** – A shipper registers a shipment with origin, destination, and size. The contract assigns it an ID and stores its initial status.
3. **Assign shipment to facility and window** – A coordinator assigns the shipment to a specific cross-dock facility and time window.
4. **Record cross-docking events** – As shipments arrive, get processed, and depart, the facility records status transitions, which update utilization metrics.
5. **Settle balances** – The contract tracks per-operator “credits” for processing shipments and exposes read-only views to support off-chain payment reconciliation.

## Branching strategy

- The **`main`** branch is reserved for:
  - Clarinet initialization files.
  - This `README.md` documentation.
  - Basic configuration such as `.gitignore`, `Clarinet.toml`, and `package.json`.
- The **`development`** branch will contain all smart contract implementations and further changes.

This keeps `main` clean and focused on project metadata, while `development` holds the evolving contract code.

## Development notes

- Contracts are written in Clarity (`.clar` files) and validated with `clarinet check`.
- No cross-contract calls or traits are used; each contract is self-contained.
- The design emphasizes simple, explicit data structures and clear public/read-only functions.

## Getting started

From the project root:

1. Install dependencies (if needed):
   - `npm install`
2. Run Clarity checks:
   - `clarinet check`
3. Run tests (once implemented):
   - `npm test`

All on-chain logic relevant to cross-docking will be implemented in the `cross-dock-coordinator` contract on the `development` branch.