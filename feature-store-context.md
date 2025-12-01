## Bigtable Schema/Serialization Context for Vertex Feature Store Replacement

**Goal:** Build a "plug-and-play" Bigtable online serving store to replace Vertex AI Feature Store.

**Required Schema Pattern:**
* **Sparse (Column-Per-Feature):** Must NOT serialize the entire feature vector into one cell.
* **Row Key:** entity_id (string)
* **Column Family:** features (e.g., item_features or user_features)
* **Column Qualifiers:** Each individual feature name from BigQuery (e.g., user_age, is_premium).
* **Timestamp:** Required to track feature freshness/versioning.

**Data Types to Serialize:**
* Features are primarily **doubles** and **booleans**.
* Need performant, compact serialization (e.g., `struct` module in Python for bytes).