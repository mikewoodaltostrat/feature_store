EXPORT DATA OPTIONS(format = 'CLOUD_PUBSUB', uri = 'https://pubsub.googleapis.com/projects/ck-vfs-testing/topics/feature-group-item-cdc') AS
(
SELECT
  TO_JSON_STRING(STRUCT(t.entity_id, t.runner, t.cyclist, t.swimmer, t.requires_garmin, t.requires_heartrate,
      t.requires_power_meter, t.premium, t.activity_type_mtb, t.activity_type_gravel, t.feature_timestamp)) AS message_data
FROM
  APPENDS(TABLE `ck-vfs-testing`.feature_store.item, CURRENT_TIMESTAMP() - INTERVAL 1 HOUR) AS t
);