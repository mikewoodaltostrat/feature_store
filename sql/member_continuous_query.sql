EXPORT DATA
OPTIONS (
    format = 'CLOUD_PUBSUB',
    uri = 'https://pubsub.googleapis.com/projects/ck-vfs-testing/topics/feature-group-member-cdc'
)
AS (
    SELECT
        TO_JSON_STRING(STRUCT(
            t.entity_id,
            t.runner,
            t.cyclist,
            t.swimmer,
            t.weight,
            t.height,
            t.premium,
            t.feature_timestamp
        )) AS message_data,
    FROM
        APPENDS(TABLE `ck-vfs-testing`.feature_store.member, CURRENT_TIMESTAMP() - INTERVAL 1 HOUR) AS t
);