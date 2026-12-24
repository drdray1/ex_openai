# OpenAI API surface (offline reference)

Generated from the official OpenAI OpenAPI 3.1 spec, [`openai/openai-openapi`](https://github.com/openai/openai-openapi) `openapi.yaml` (spec version 2.3.0, sha256 `4025c898ced72b216471519e2fd09f6f8df4efbf9390096124fe0cdf9b2a4da7`).

Base URL: `https://api.openai.com/v1` (paths below are relative to it).

Counts: **369 active operations** in 26 resource groups, 7 Responses beta variants (`?beta=true` path keys), and 61 deprecated/retired operations (listed at the end, **out of scope**).

## Conventions

- Auth: `Authorization: Bearer $OPENAI_API_KEY` (spec security scheme `ApiKeyAuth`, HTTP bearer).
- Operations marked `admin key` in the Flags column use `AdminApiKeyAuth`: they need an organization **Admin API key** as the bearer token.
- Optional request headers `OpenAI-Organization` and `OpenAI-Project` select the org/project for keys that belong to several.
- `store: false` is accepted on `POST /responses` and `POST /chat/completions` (HIPAA / Zero Data Retention friendly default).
- Flags: `multipart` = request accepts `multipart/form-data`; `SSE` = response can be `text/event-stream` (streaming); `binary` = response can be raw bytes; `hdr X` = optional request header X.
- Path keys containing `?beta=true` are spec duplicates of the Responses endpoints for the `OpenAI-Beta: responses_multi_agent=v1` beta; the real request path is the same without the query key.

## Index

| Resource | Active operations |
|---|---|
| [responses](#responses) | 7 |
| [chat](#chat) | 6 |
| [conversations](#conversations) | 8 |
| [models](#models) | 3 |
| [embeddings](#embeddings) | 1 |
| [moderations](#moderations) | 1 |
| [audio](#audio) | 9 |
| [files](#files) | 5 |
| [uploads](#uploads) | 4 |
| [vector_stores](#vectorstores) | 16 |
| [images](#images) | 2 |
| [batches](#batches) | 4 |
| [realtime](#realtime) | 9 |
| [live](#live) | 7 |
| [webhook_endpoints](#webhookendpoints) | 7 |
| [webhook_event_types](#webhookeventtypes) | 1 |
| [agents](#agents) | 64 |
| [containers](#containers) | 9 |
| [skills](#skills) | 11 |
| [chatkit](#chatkit) | 6 |
| [vaults](#vaults) | 10 |
| [organization](#organization) | 162 |
| [projects](#projects) | 13 |
| [safety](#safety) | 2 |
| [decisions](#decisions) | 1 |
| [content_provenance_checks](#contentprovenancechecks) | 1 |

## responses

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/responses` | `createResponse` | Create a model response | application/json | SSE |
| GET | `/responses/{response_id}` | `getResponse` | Get a model response | - | SSE |
| DELETE | `/responses/{response_id}` | `deleteResponse` | Delete a model response | - | - |
| POST | `/responses/{response_id}/cancel` | `cancelResponse` | Cancel a response | - | - |
| GET | `/responses/{response_id}/input_items` | `listInputItems` | List input items | - | - |
| POST | `/responses/input_tokens` | `Getinputtokencounts` | Get input token counts | application/json | - |
| POST | `/responses/compact` | `Compactconversation` | Compact conversation | application/json | - |

## chat

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/chat/completions` | `listChatCompletions` | List Chat Completions | - | - |
| POST | `/chat/completions` | `createChatCompletion` | Create chat completion | application/json | SSE |
| GET | `/chat/completions/{completion_id}` | `getChatCompletion` | Get chat completion | - | - |
| POST | `/chat/completions/{completion_id}` | `updateChatCompletion` | Update chat completion | application/json | - |
| DELETE | `/chat/completions/{completion_id}` | `deleteChatCompletion` | Delete chat completion | - | - |
| GET | `/chat/completions/{completion_id}/messages` | `getChatCompletionMessages` | Get chat messages | - | - |

## conversations

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/conversations/{conversation_id}/items` | `createConversationItems` | Create items | application/json | - |
| GET | `/conversations/{conversation_id}/items` | `listConversationItems` | List items | - | - |
| GET | `/conversations/{conversation_id}/items/{item_id}` | `getConversationItem` | Retrieve an item | - | - |
| DELETE | `/conversations/{conversation_id}/items/{item_id}` | `deleteConversationItem` | Delete an item | - | - |
| POST | `/conversations` | `createConversation` | Create a conversation | application/json | - |
| GET | `/conversations/{conversation_id}` | `getConversation` | Retrieve a conversation | - | - |
| DELETE | `/conversations/{conversation_id}` | `deleteConversation` | Delete a conversation | - | - |
| POST | `/conversations/{conversation_id}` | `updateConversation` | Update a conversation | application/json | - |

## models

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/models` | `listModels` | List models | - | - |
| GET | `/models/{model}` | `retrieveModel` | Retrieve model | - | - |
| DELETE | `/models/{model}` | `deleteModel` | Delete a fine-tuned model | - | - |

## embeddings

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/embeddings` | `createEmbedding` | Create embeddings | application/json | - |

## moderations

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/moderations` | `createModeration` | Create moderation | application/json | - |

## audio

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/audio/speech` | `createSpeech` | Create speech | application/json | SSE, binary |
| POST | `/audio/transcriptions` | `createTranscription` | Create transcription | multipart/form-data | multipart, SSE |
| POST | `/audio/voice_consents` | `createVoiceConsent` | Create voice consent | multipart/form-data | multipart |
| GET | `/audio/voice_consents` | `listVoiceConsents` | List voice consents | - | - |
| GET | `/audio/voice_consents/{consent_id}` | `getVoiceConsent` | Retrieve voice consent | - | - |
| POST | `/audio/voice_consents/{consent_id}` | `updateVoiceConsent` | Update voice consent | application/json | - |
| DELETE | `/audio/voice_consents/{consent_id}` | `deleteVoiceConsent` | Delete voice consent | - | - |
| POST | `/audio/voices` | `createVoice` | Create voice | application/json, multipart/form-data | multipart |
| DELETE | `/audio/voices/{voice_id}` | `deleteVoice` | Delete voice | - | - |

## files

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/files` | `listFiles` | List files | - | - |
| POST | `/files` | `createFile` | Upload file | multipart/form-data | multipart |
| DELETE | `/files/{file_id}` | `deleteFile` | Delete file | - | - |
| GET | `/files/{file_id}` | `retrieveFile` | Retrieve file | - | - |
| GET | `/files/{file_id}/content` | `downloadFile` | Retrieve file content | - | binary |

## uploads

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/uploads` | `createUpload` | Create upload | application/json | - |
| POST | `/uploads/{upload_id}/cancel` | `cancelUpload` | Cancel upload | - | - |
| POST | `/uploads/{upload_id}/complete` | `completeUpload` | Complete upload | application/json | - |
| POST | `/uploads/{upload_id}/parts` | `addUploadPart` | Add upload part | multipart/form-data | multipart |

## vector_stores

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/vector_stores` | `listVectorStores` | List vector stores | - | - |
| POST | `/vector_stores` | `createVectorStore` | Create vector store | application/json | - |
| GET | `/vector_stores/{vector_store_id}` | `getVectorStore` | Retrieve vector store | - | - |
| POST | `/vector_stores/{vector_store_id}` | `modifyVectorStore` | Modify vector store | application/json | - |
| DELETE | `/vector_stores/{vector_store_id}` | `deleteVectorStore` | Delete vector store | - | - |
| POST | `/vector_stores/{vector_store_id}/file_batches` | `createVectorStoreFileBatch` | Create vector store file batch | application/json | - |
| GET | `/vector_stores/{vector_store_id}/file_batches/{batch_id}` | `getVectorStoreFileBatch` | Retrieve vector store file batch | - | - |
| POST | `/vector_stores/{vector_store_id}/file_batches/{batch_id}/cancel` | `cancelVectorStoreFileBatch` | Cancel vector store file batch | - | - |
| GET | `/vector_stores/{vector_store_id}/file_batches/{batch_id}/files` | `listFilesInVectorStoreBatch` | List vector store files in a batch | - | - |
| GET | `/vector_stores/{vector_store_id}/files` | `listVectorStoreFiles` | List vector store files | - | - |
| POST | `/vector_stores/{vector_store_id}/files` | `createVectorStoreFile` | Create vector store file | application/json | - |
| GET | `/vector_stores/{vector_store_id}/files/{file_id}` | `getVectorStoreFile` | Retrieve vector store file | - | - |
| DELETE | `/vector_stores/{vector_store_id}/files/{file_id}` | `deleteVectorStoreFile` | Delete vector store file | - | - |
| POST | `/vector_stores/{vector_store_id}/files/{file_id}` | `updateVectorStoreFileAttributes` | Update vector store file attributes | application/json | - |
| GET | `/vector_stores/{vector_store_id}/files/{file_id}/content` | `retrieveVectorStoreFileContent` | Retrieve vector store file content | - | - |
| POST | `/vector_stores/{vector_store_id}/search` | `searchVectorStore` | Search vector store | application/json | - |

## images

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/images/edits` | `createImageEdit` | Create image edit | application/json, multipart/form-data | multipart, SSE |
| POST | `/images/generations` | `createImage` | Create image | application/json | SSE |

## batches

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/batches` | `createBatch` | Create batch | application/json | - |
| GET | `/batches` | `listBatches` | List batches | - | - |
| GET | `/batches/{batch_id}` | `retrieveBatch` | Retrieve batch | - | - |
| POST | `/batches/{batch_id}/cancel` | `cancelBatch` | Cancel batch | - | - |

## realtime

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/realtime/calls` | `create-realtime-call` | Create call | application/sdp, multipart/form-data | multipart |
| POST | `/realtime/calls/{call_id}/accept` | `accept-realtime-call` | Accept call | application/json | - |
| POST | `/realtime/calls/{call_id}/hangup` | `hangup-realtime-call` | Hang up call | - | - |
| POST | `/realtime/calls/{call_id}/refer` | `refer-realtime-call` | Refer call | application/json | - |
| POST | `/realtime/calls/{call_id}/reject` | `reject-realtime-call` | Reject call | application/json | - |
| POST | `/realtime/client_secrets` | `create-realtime-client-secret` | Create client secret | application/json | - |
| POST | `/realtime/sessions` | `create-realtime-session` | Create session | application/json | - |
| POST | `/realtime/transcription_sessions` | `create-realtime-transcription-session` | Create transcription session | application/json | - |
| POST | `/realtime/translations/client_secrets` | `create-realtime-translation-client-secret` | Create translation client secret | application/json | - |

## live

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/live/sessions` | `create-live` | Create session | application/json | - |
| POST | `/live/sessions/{session_id}/accept` | `accept-live-session` | Accept call | application/json | - |
| POST | `/live/sessions/{session_id}/fork` | `fork-live-session` | Fork session | application/json | - |
| POST | `/live/sessions/{session_id}/hangup` | `hangup-live-session` | Hang up session | - | - |
| POST | `/live/sessions/{session_id}/refer` | `refer-live-session` | Transfer call | application/json | - |
| POST | `/live/sessions/{session_id}/reject` | `reject-live-session` | Reject call | application/json | - |
| GET | `/live/sessions/{session_id}/content` | `download-live-recording` | Download recording | - | binary |

## webhook_endpoints

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/webhook_endpoints` | `ListWebhookEndpoints` | List Webhook Endpoints | - | - |
| POST | `/webhook_endpoints` | `CreateWebhookEndpoint` | Create Webhook Endpoint | application/json | - |
| GET | `/webhook_endpoints/{webhook_endpoint_id}` | `RetrieveWebhookEndpoint` | Retrieve Webhook Endpoint | - | - |
| POST | `/webhook_endpoints/{webhook_endpoint_id}` | `UpdateWebhookEndpoint` | Update Webhook Endpoint | application/json | - |
| DELETE | `/webhook_endpoints/{webhook_endpoint_id}` | `DeleteWebhookEndpoint` | Delete Webhook Endpoint | - | - |
| POST | `/webhook_endpoints/{webhook_endpoint_id}/rotate_secret` | `RotateWebhookEndpointSigningSecret` | Rotate Webhook Endpoint Signing Secret | application/json | - |
| POST | `/webhook_endpoints/{webhook_endpoint_id}/test` | `TestWebhookEndpoint` | Test Webhook Endpoint | application/json | - |

## webhook_event_types

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/webhook_event_types` | `ListWebhookEventTypes` | List Webhook Event Types | - | - |

## agents

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/agents/automations` | `createAgentAutomation` | Create an automation | application/json | - |
| GET | `/agents/automations` | `listAgentAutomations` | List automations | - | - |
| GET | `/agents/automations/{automation_id}` | `getAgentAutomation` | Get an automation | - | - |
| POST | `/agents/automations/{automation_id}` | `updateAgentAutomation` | Update an automation | application/json | - |
| DELETE | `/agents/automations/{automation_id}` | `deleteAgentAutomation` | Delete an automation | - | - |
| POST | `/agents/automations/{automation_id}/pause` | `pauseAgentAutomation` | Pause an automation | - | - |
| POST | `/agents/automations/{automation_id}/resume` | `resumeAgentAutomation` | Resume an automation | - | - |
| POST | `/agents/automations/{automation_id}/invocations` | `createAgentAutomationInvocation` | Invoke an automation | - | - |
| GET | `/agents/automations/{automation_id}/invocations` | `listAgentAutomationInvocations` | List automation invocations | - | - |
| GET | `/agents/automations/{automation_id}/invocations/{invocation_id}` | `getAgentAutomationInvocation` | Get an automation invocation | - | - |
| GET | `/agents/environments` | `listAgentEnvironments` | List agent environments | - | - |
| POST | `/agents/environments` | `createAgentEnvironment` | Create an agent environment | application/json | hdr Idempotency-Key |
| GET | `/agents/environments/{environment_id}` | `retrieveAgentEnvironment` | Retrieve an agent environment | - | - |
| GET | `/agents/environments/{environment_id}/files` | `listAgentEnvironmentFiles` | List agent environment files | - | - |
| POST | `/agents/environments/{environment_id}/files` | `createAgentEnvironmentFile` | Write an agent environment file | application/json | - |
| POST | `/agents/history_stores` | `createHistoryStore` | Create a history store | application/json | - |
| GET | `/agents/history_stores` | `listHistoryStores` | List history stores | - | - |
| GET | `/agents/history_stores/{store_id}` | `retrieveHistoryStore` | Retrieve a history store | - | - |
| POST | `/agents/history_stores/{store_id}` | `updateHistoryStore` | Update a history store | application/json | - |
| DELETE | `/agents/history_stores/{store_id}` | `deleteHistoryStore` | Delete a history store | - | - |
| GET | `/agents/history_stores/{store_id}/sessions` | `listHistoryStoreSessions` | List history store sessions | - | - |
| POST | `/agents/memory_stores` | `createMemoryStore` | Create a memory store | application/json | - |
| GET | `/agents/memory_stores` | `listMemoryStores` | List memory stores | - | - |
| GET | `/agents/memory_stores/{store_id}` | `retrieveMemoryStore` | Retrieve a memory store | - | - |
| POST | `/agents/memory_stores/{store_id}` | `updateMemoryStore` | Update a memory store | application/json | - |
| POST | `/agents/memory_stores/{store_id}/notes` | `createMemoryNote` | Create a memory note | application/json | - |
| GET | `/agents/memory_stores/{store_id}/notes` | `listMemoryNotes` | List memory notes | - | - |
| GET | `/agents/memory_stores/{store_id}/notes/{note_id}` | `retrieveMemoryNote` | Retrieve a memory note | - | - |
| POST | `/agents/memory_stores/{store_id}/notes/{note_id}` | `updateMemoryNote` | Update a memory note | application/json | - |
| DELETE | `/agents/memory_stores/{store_id}/notes/{note_id}` | `deleteMemoryNote` | Delete a memory note | - | - |
| GET | `/agents/sessions/{session_id}/subagents` | `listAgentSessionSubagents` | List session subagents | - | - |
| GET | `/agents/sessions/{session_id}/subagents/{subagent_id}` | `retrieveAgentSessionSubagent` | Retrieve a session subagent | - | - |
| GET | `/agents/sessions/{session_id}/subagents/{subagent_id}/items` | `listAgentSessionSubagentItems` | List subagent items | - | - |
| GET | `/agents/sessions/{session_id}/subagents/{subagent_id}/turns` | `listAgentSessionSubagentTurns` | List subagent turns | - | - |
| GET | `/agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}` | `retrieveAgentSessionSubagentTurn` | Retrieve a subagent turn | - | - |
| GET | `/agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}/items` | `listAgentSessionSubagentTurnItems` | List subagent turn items | - | - |
| GET | `/agents` | `listAgents` | List agents | - | - |
| POST | `/agents` | `createAgent` | Create an agent | application/json | - |
| GET | `/agents/{agent_id}` | `retrieveAgent` | Retrieve an agent | - | - |
| POST | `/agents/{agent_id}` | `updateAgent` | Update an agent | application/json | - |
| DELETE | `/agents/{agent_id}` | `deleteAgent` | Delete an agent | - | - |
| GET | `/agents/environments/templates` | `listAgentEnvironmentTemplates` | List agent environment templates | - | - |
| POST | `/agents/environments/templates` | `createAgentEnvironmentTemplate` | Create an agent environment template | application/json | - |
| GET | `/agents/environments/templates/{environment_template_id}` | `retrieveAgentEnvironmentTemplate` | Retrieve an agent environment template | - | - |
| POST | `/agents/environments/templates/{environment_template_id}` | `updateAgentEnvironmentTemplate` | Update an agent environment template | application/json | - |
| DELETE | `/agents/environments/templates/{environment_template_id}` | `deleteAgentEnvironmentTemplate` | Delete an agent environment template | - | - |
| GET | `/agents/sessions` | `listAgentSessions` | List agent sessions | - | - |
| POST | `/agents/sessions` | `createAgentSession` | Create an agent session | application/json | SSE |
| GET | `/agents/sessions/{session_id}` | `retrieveAgentSession` | Retrieve an agent session | - | - |
| POST | `/agents/sessions/{session_id}` | `updateAgentSession` | Update an agent session | application/json | - |
| DELETE | `/agents/sessions/{session_id}` | `deleteAgentSession` | Delete an agent session | - | - |
| GET | `/agents/sessions/{session_id}/artifacts` | `listAgentSessionArtifacts` | List agent session artifacts | - | - |
| GET | `/agents/sessions/{session_id}/artifacts/{artifact_id}` | `retrieveAgentSessionArtifact` | Retrieve an agent session artifact | - | - |
| DELETE | `/agents/sessions/{session_id}/artifacts/{artifact_id}` | `deleteAgentSessionArtifact` | Delete an agent session artifact | - | - |
| GET | `/agents/sessions/{session_id}/artifacts/{artifact_id}/content` | `retrieveAgentSessionArtifactContent` | Retrieve agent session artifact content | - | binary |
| GET | `/agents/sessions/{session_id}/events` | `listAgentSessionEvents` | Stream agent session events | - | SSE |
| POST | `/agents/sessions/{session_id}/events` | `createAgentSessionEvents` | Create agent session input events | application/json | hdr Idempotency-Key |
| GET | `/agents/sessions/{session_id}/items` | `listAgentSessionItems` | List agent session items | - | - |
| GET | `/agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations` | `listAgentSessionOutcomeEvaluations` | List evaluations | - | - |
| GET | `/agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations/{evaluation_id}` | `getAgentSessionOutcomeEvaluation` | Get an evaluation | - | - |
| GET | `/agents/sessions/{session_id}/traces` | `listAgentSessionTraces` | List agent session traces | - | - |
| GET | `/agents/sessions/{session_id}/turns` | `listAgentSessionTurns` | List agent session turns | - | - |
| GET | `/agents/sessions/{session_id}/turns/{turn_id}` | `retrieveAgentSessionTurn` | Retrieve an agent session turn | - | - |
| GET | `/agents/sessions/{session_id}/turns/{turn_id}/items` | `listAgentSessionTurnItems` | List agent session turn items | - | - |

## containers

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/containers` | `ListContainers` | List containers | - | - |
| POST | `/containers` | `CreateContainer` | Create container | application/json | - |
| GET | `/containers/{container_id}` | `RetrieveContainer` | Retrieve container | - | - |
| DELETE | `/containers/{container_id}` | `DeleteContainer` | Delete a container | - | - |
| POST | `/containers/{container_id}/files` | `CreateContainerFile` | Create container file | application/json, multipart/form-data | multipart |
| GET | `/containers/{container_id}/files` | `ListContainerFiles` | List container files | - | - |
| GET | `/containers/{container_id}/files/{file_id}` | `RetrieveContainerFile` | Retrieve container file | - | - |
| DELETE | `/containers/{container_id}/files/{file_id}` | `DeleteContainerFile` | Delete a container file | - | - |
| GET | `/containers/{container_id}/files/{file_id}/content` | `RetrieveContainerFileContent` | Retrieve container file content | - | binary |

## skills

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/skills` | `CreateSkill` | Create Skill | application/json, multipart/form-data | multipart |
| GET | `/skills` | `ListSkills` | List Skills | - | - |
| DELETE | `/skills/{skill_id}` | `DeleteSkill` | Delete Skill | - | - |
| GET | `/skills/{skill_id}` | `GetSkill` | Get Skill | - | - |
| POST | `/skills/{skill_id}` | `UpdateSkillDefaultVersion` | Update Skill Default Version | application/json | - |
| GET | `/skills/{skill_id}/content` | `GetSkillContent` | Get Skill Content | - | - |
| POST | `/skills/{skill_id}/versions` | `CreateSkillVersion` | Create Skill Version | application/json, multipart/form-data | multipart |
| GET | `/skills/{skill_id}/versions` | `ListSkillVersions` | List Skill Versions | - | - |
| GET | `/skills/{skill_id}/versions/{version}` | `GetSkillVersion` | Get Skill Version | - | - |
| DELETE | `/skills/{skill_id}/versions/{version}` | `DeleteSkillVersion` | Delete Skill Version | - | - |
| GET | `/skills/{skill_id}/versions/{version}/content` | `GetSkillVersionContent` | Get Skill Version Content | - | - |

## chatkit

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/chatkit/sessions/{session_id}/cancel` | `CancelChatSessionMethod` | Cancel a ChatKit session | - | - |
| POST | `/chatkit/sessions` | `CreateChatSessionMethod` | Create a ChatKit session | application/json | - |
| GET | `/chatkit/threads/{thread_id}/items` | `ListThreadItemsMethod` | List ChatKit thread items | - | - |
| GET | `/chatkit/threads/{thread_id}` | `GetThreadMethod` | Retrieve a ChatKit thread | - | - |
| DELETE | `/chatkit/threads/{thread_id}` | `DeleteThreadMethod` | Delete a ChatKit thread | - | - |
| GET | `/chatkit/threads` | `ListThreadsMethod` | List ChatKit threads | - | - |

## vaults

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/vaults` | `listVaults` | List vaults | - | - |
| POST | `/vaults` | `createVault` | Create a vault | application/json | - |
| GET | `/vaults/{vault_id}` | `retrieveVault` | Retrieve a vault | - | - |
| POST | `/vaults/{vault_id}` | `updateVault` | Update a vault | application/json | - |
| DELETE | `/vaults/{vault_id}` | `deleteVault` | Delete a vault | - | - |
| GET | `/vaults/{vault_id}/credentials` | `listVaultCredentials` | List vault credentials | - | - |
| POST | `/vaults/{vault_id}/credentials` | `createVaultCredential` | Create a vault credential | application/json | - |
| GET | `/vaults/{vault_id}/credentials/{credential_id}` | `retrieveVaultCredential` | Retrieve a vault credential | - | - |
| POST | `/vaults/{vault_id}/credentials/{credential_id}` | `rotateVaultCredential` | Update a vault credential | application/json | - |
| DELETE | `/vaults/{vault_id}/credentials/{credential_id}` | `deleteVaultCredential` | Delete a vault credential | - | - |

## organization

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/organization/admin_api_keys` | `admin-api-keys-list` | List all organization and project API keys. | - | admin key |
| POST | `/organization/admin_api_keys` | `admin-api-keys-create` | Create admin API key | application/json | admin key |
| GET | `/organization/admin_api_keys/{key_id}` | `admin-api-keys-get` | Retrieve admin API key | - | admin key |
| DELETE | `/organization/admin_api_keys/{key_id}` | `admin-api-keys-delete` | Delete admin API key | - | admin key |
| GET | `/organization/audit_logs` | `list-audit-logs` | List audit logs | - | admin key |
| GET | `/organization/certificates` | `listOrganizationCertificates` | List organization certificates | - | admin key |
| POST | `/organization/certificates` | `uploadCertificate` | Upload certificate | application/json | admin key |
| POST | `/organization/certificates/activate` | `activateOrganizationCertificates` | Activate certificates for organization | application/json | admin key |
| POST | `/organization/certificates/deactivate` | `deactivateOrganizationCertificates` | Deactivate certificates for organization | application/json | admin key |
| GET | `/organization/certificates/{certificate_id}` | `getCertificate` | Get certificate | - | admin key |
| POST | `/organization/certificates/{certificate_id}` | `modifyCertificate` | Modify certificate | application/json | admin key |
| DELETE | `/organization/certificates/{certificate_id}` | `deleteCertificate` | Delete certificate | - | admin key |
| GET | `/organization/costs` | `usage-costs` | Costs | - | admin key |
| GET | `/organization/data_retention` | `retrieve-organization-data-retention` | Retrieve organization data retention | - | admin key |
| POST | `/organization/data_retention` | `update-organization-data-retention` | Update organization data retention | application/json | admin key |
| GET | `/organization/groups` | `list-groups` | List groups | - | admin key |
| POST | `/organization/groups` | `create-group` | Create group | application/json | admin key |
| GET | `/organization/groups/{group_id}` | `retrieve-group` | Retrieve group | - | admin key |
| POST | `/organization/groups/{group_id}` | `update-group` | Update group | application/json | admin key |
| DELETE | `/organization/groups/{group_id}` | `delete-group` | Delete group | - | admin key |
| GET | `/organization/groups/{group_id}/roles` | `list-group-role-assignments` | List group organization role assignments | - | admin key |
| POST | `/organization/groups/{group_id}/roles` | `assign-group-role` | Assign organization role to group | application/json | admin key |
| GET | `/organization/groups/{group_id}/roles/{role_id}` | `retrieve-group-role` | Retrieve group organization role | - | admin key |
| DELETE | `/organization/groups/{group_id}/roles/{role_id}` | `unassign-group-role` | Unassign organization role from group | - | admin key |
| GET | `/organization/groups/{group_id}/users` | `list-group-users` | List group users | - | admin key |
| POST | `/organization/groups/{group_id}/users` | `add-group-user` | Add group user | application/json | admin key |
| GET | `/organization/groups/{group_id}/users/{user_id}` | `retrieve-group-user` | Retrieve group user | - | admin key |
| DELETE | `/organization/groups/{group_id}/users/{user_id}` | `remove-group-user` | Remove group user | - | admin key |
| GET | `/organization/invites` | `list-invites` | List invites | - | admin key |
| POST | `/organization/invites` | `inviteUser` | Create invite | application/json | admin key |
| GET | `/organization/invites/{invite_id}` | `retrieve-invite` | Retrieve invite | - | admin key |
| DELETE | `/organization/invites/{invite_id}` | `delete-invite` | Delete invite | - | admin key |
| GET | `/organization/projects` | `list-projects` | List projects | - | admin key |
| POST | `/organization/projects` | `create-project` | Create project | application/json | admin key |
| GET | `/organization/projects/{project_id}` | `retrieve-project` | Retrieve project | - | admin key |
| POST | `/organization/projects/{project_id}` | `modify-project` | Modify project | application/json | admin key |
| GET | `/organization/projects/{project_id}/api_keys` | `list-project-api-keys` | List project API keys | - | admin key |
| GET | `/organization/projects/{project_id}/api_keys/{api_key_id}` | `retrieve-project-api-key` | Retrieve project API key | - | admin key |
| DELETE | `/organization/projects/{project_id}/api_keys/{api_key_id}` | `delete-project-api-key` | Delete project API key | - | admin key |
| POST | `/organization/projects/{project_id}/api_keys/{api_key_id}` | `update-project-api-key` | Update project API key | application/json | admin key |
| POST | `/organization/projects/{project_id}/archive` | `archive-project` | Archive project | - | admin key |
| GET | `/organization/projects/{project_id}/certificates` | `listProjectCertificates` | List project certificates | - | admin key |
| POST | `/organization/projects/{project_id}/certificates/activate` | `activateProjectCertificates` | Activate certificates for project | application/json | admin key |
| POST | `/organization/projects/{project_id}/certificates/deactivate` | `deactivateProjectCertificates` | Deactivate certificates for project | application/json | admin key |
| GET | `/organization/projects/{project_id}/data_retention` | `retrieve-project-data-retention` | Retrieve project data retention | - | admin key |
| POST | `/organization/projects/{project_id}/data_retention` | `update-project-data-retention` | Update project data retention | application/json | admin key |
| GET | `/organization/projects/{project_id}/groups` | `list-project-groups` | List project groups | - | admin key |
| POST | `/organization/projects/{project_id}/groups` | `add-project-group` | Add project group | application/json | admin key |
| GET | `/organization/projects/{project_id}/groups/{group_id}` | `retrieve-project-group` | Retrieve project group | - | admin key |
| DELETE | `/organization/projects/{project_id}/groups/{group_id}` | `remove-project-group` | Remove project group | - | admin key |
| GET | `/organization/projects/{project_id}/hosted_tool_permissions` | `retrieve-project-hosted-tool-permissions` | Retrieve project hosted tool permissions | - | admin key |
| POST | `/organization/projects/{project_id}/hosted_tool_permissions` | `update-project-hosted-tool-permissions` | Modify project hosted tool permissions | application/json | admin key |
| GET | `/organization/projects/{project_id}/model_permissions` | `retrieve-project-model-permissions` | Retrieve project model permissions | - | admin key |
| POST | `/organization/projects/{project_id}/model_permissions` | `update-project-model-permissions` | Modify project model permissions | application/json | admin key |
| DELETE | `/organization/projects/{project_id}/model_permissions` | `delete-project-model-permissions` | Delete project model permissions | - | admin key |
| GET | `/organization/projects/{project_id}/rate_limits` | `list-project-rate-limits` | List project rate limits | - | admin key |
| POST | `/organization/projects/{project_id}/rate_limits/{rate_limit_id}` | `update-project-rate-limits` | Modify project rate limit | application/json | admin key |
| GET | `/organization/projects/{project_id}/service_accounts` | `list-project-service-accounts` | List project service accounts | - | admin key |
| POST | `/organization/projects/{project_id}/service_accounts` | `create-project-service-account` | Create project service account | application/json | admin key |
| GET | `/organization/projects/{project_id}/service_accounts/{service_account_id}` | `retrieve-project-service-account` | Retrieve project service account | - | admin key |
| POST | `/organization/projects/{project_id}/service_accounts/{service_account_id}` | `update-project-service-account` | Update project service account | application/json | admin key |
| DELETE | `/organization/projects/{project_id}/service_accounts/{service_account_id}` | `delete-project-service-account` | Delete project service account | - | admin key |
| GET | `/organization/projects/{project_id}/spend_alerts` | `list-project-spend-alerts` | List project spend alerts | - | admin key |
| POST | `/organization/projects/{project_id}/spend_alerts` | `create-project-spend-alert` | Create project spend alert | application/json | admin key |
| GET | `/organization/projects/{project_id}/spend_alerts/{alert_id}` | `retrieve-project-spend-alert` | Retrieve project spend alert | - | admin key |
| POST | `/organization/projects/{project_id}/spend_alerts/{alert_id}` | `update-project-spend-alert` | Update project spend alert | application/json | admin key |
| DELETE | `/organization/projects/{project_id}/spend_alerts/{alert_id}` | `delete-project-spend-alert` | Delete project spend alert | - | admin key |
| GET | `/organization/projects/{project_id}/users` | `list-project-users` | List project users | - | admin key |
| POST | `/organization/projects/{project_id}/users` | `create-project-user` | Create project user | application/json | admin key |
| GET | `/organization/projects/{project_id}/users/{user_id}` | `retrieve-project-user` | Retrieve project user | - | admin key |
| POST | `/organization/projects/{project_id}/users/{user_id}` | `modify-project-user` | Modify project user | application/json | admin key |
| DELETE | `/organization/projects/{project_id}/users/{user_id}` | `delete-project-user` | Delete project user | - | admin key |
| GET | `/organization/roles` | `list-roles` | List organization roles | - | admin key |
| POST | `/organization/roles` | `create-role` | Create organization role | application/json | admin key |
| GET | `/organization/roles/{role_id}` | `retrieve-role` | Retrieve organization role | - | admin key |
| POST | `/organization/roles/{role_id}` | `update-role` | Update organization role | application/json | admin key |
| DELETE | `/organization/roles/{role_id}` | `delete-role` | Delete organization role | - | admin key |
| GET | `/organization/spend_alerts` | `list-organization-spend-alerts` | List organization spend alerts | - | admin key |
| POST | `/organization/spend_alerts` | `create-organization-spend-alert` | Create organization spend alert | application/json | admin key |
| GET | `/organization/spend_alerts/{alert_id}` | `retrieve-organization-spend-alert` | Retrieve organization spend alert | - | admin key |
| POST | `/organization/spend_alerts/{alert_id}` | `update-organization-spend-alert` | Update organization spend alert | application/json | admin key |
| DELETE | `/organization/spend_alerts/{alert_id}` | `delete-organization-spend-alert` | Delete organization spend alert | - | admin key |
| GET | `/organization/usage/audio_speeches` | `usage-audio-speeches` | Audio speeches | - | admin key |
| GET | `/organization/usage/audio_transcriptions` | `usage-audio-transcriptions` | Audio transcriptions | - | admin key |
| GET | `/organization/usage/code_interpreter_sessions` | `usage-code-interpreter-sessions` | Code interpreter sessions | - | admin key |
| GET | `/organization/usage/completions` | `usage-completions` | Completions | - | admin key |
| GET | `/organization/usage/embeddings` | `usage-embeddings` | Embeddings | - | admin key |
| GET | `/organization/usage/file_search_calls` | `usage-file-search-calls` | File search calls | - | admin key |
| GET | `/organization/usage/images` | `usage-images` | Images | - | admin key |
| GET | `/organization/usage/moderations` | `usage-moderations` | Moderations | - | admin key |
| GET | `/organization/usage/vector_stores` | `usage-vector-stores` | Vector stores | - | admin key |
| GET | `/organization/usage/web_search_calls` | `usage-web-search-calls` | Web search calls | - | admin key |
| GET | `/organization/users` | `list-users` | List users | - | admin key |
| GET | `/organization/users/{user_id}` | `retrieve-user` | Retrieve user | - | admin key |
| POST | `/organization/users/{user_id}` | `modify-user` | Modify user | application/json | admin key |
| DELETE | `/organization/users/{user_id}` | `delete-user` | Delete user | - | admin key |
| GET | `/organization/users/{user_id}/roles` | `list-user-role-assignments` | List user organization role assignments | - | admin key |
| POST | `/organization/users/{user_id}/roles` | `assign-user-role` | Assign organization role to user | application/json | admin key |
| GET | `/organization/users/{user_id}/roles/{role_id}` | `retrieve-user-role` | Retrieve user organization role | - | admin key |
| DELETE | `/organization/users/{user_id}/roles/{role_id}` | `unassign-user-role` | Unassign organization role from user | - | admin key |
| POST | `/organization/external_keys` | `Addanexternalkeyconfigforanorganization` | Add an external key config for an organization | application/json | admin key |
| GET | `/organization/external_keys` | `Listtheexternalkeyconfigsregisteredontheuser'sorganization` | List the external key configs registered on the user's organization | - | admin key |
| GET | `/organization/external_keys/{external_key_id}` | `Retrieveanexternalkeyregistration` | Retrieve an external key registration | - | admin key |
| DELETE | `/organization/external_keys/{external_key_id}` | `Deleteanexternalkeyconfigfortheuser'sorganization` | Delete an external key config for the user's organization | - | admin key |
| POST | `/organization/external_keys/{external_key_id}/validate` | `Validateanexternalkeyconfigfortheuser'sorganization` | Validate an external key config for the user's organization | - | admin key |
| GET | `/organization/text_watermarking` | `Getorganizationtextwatermarkingsettings` | Get organization text watermarking settings | - | admin key |
| POST | `/organization/text_watermarking` | `Updateorganizationtextwatermarkingsettings` | Update organization text watermarking settings | application/json | admin key |
| GET | `/organization/projects/{project_id}/text_watermarking` | `Getprojecttextwatermarkingsettings` | Get project text watermarking settings | - | admin key |
| POST | `/organization/projects/{project_id}/text_watermarking` | `Updateprojecttextwatermarkingsettings` | Update project text watermarking settings | application/json | admin key |
| GET | `/organization` | `GetOrganizationProfile` | Get organization | - | admin key |
| POST | `/organization` | `UpdateOrganizationProfile` | Update organization | application/json | admin key |
| GET | `/organization/service_tier_settings` | `Retrieveorganizationservicetiersettings` | Retrieve organization service tier settings | - | admin key |
| POST | `/organization/service_tier_settings` | `Updateorganizationservicetiersettings` | Update organization service tier settings | application/json | admin key |
| GET | `/organization/api_key_settings` | `RetrieveorganizationAPIkeysettings` | Retrieve organization API key settings | - | admin key |
| POST | `/organization/api_key_settings` | `UpdateorganizationAPIkeysettings` | Update organization API key settings | application/json | admin key |
| GET | `/organization/workload_identity_providers` | `ListPlatformworkloadidentityproviders` | List Platform workload identity providers | - | admin key |
| POST | `/organization/workload_identity_providers` | `CreatePlatformworkloadidentityprovider` | Create Platform workload identity provider | application/json | admin key |
| GET | `/organization/workload_identity_providers/{workload_identity_provider_id}` | `RetrievePlatformworkloadidentityprovider` | Retrieve Platform workload identity provider | - | admin key |
| POST | `/organization/workload_identity_providers/{workload_identity_provider_id}` | `UpdatePlatformworkloadidentityprovider` | Update Platform workload identity provider | application/json | admin key |
| DELETE | `/organization/workload_identity_providers/{workload_identity_provider_id}` | `DeletePlatformworkloadidentityprovider` | Delete Platform workload identity provider | - | admin key |
| GET | `/organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules` | `ListPlatformworkloadidentityfederationrules` | List Platform workload identity federation rules | - | admin key |
| POST | `/organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules` | `CreatePlatformworkloadidentityfederationrule` | Create Platform workload identity federation rule | application/json | admin key |
| GET | `/organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` | `RetrievePlatformworkloadidentityfederationrule` | Retrieve Platform workload identity federation rule | - | admin key |
| POST | `/organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` | `UpdatePlatformworkloadidentityfederationrule` | Update Platform workload identity federation rule | application/json | admin key |
| DELETE | `/organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` | `DeletePlatformworkloadidentityfederationrule` | Delete Platform workload identity federation rule | - | admin key |
| GET | `/organization/usage/decisions` | `OrganizationDecisionsusage` | Decisions | - | admin key |
| GET | `/organization/external_storage` | `Listexternalstorageconfigurations` | List external storage configurations | - | admin key |
| POST | `/organization/external_storage` | `Createanexternalstorageconfiguration` | Create an external storage configuration | application/json | admin key |
| GET | `/organization/external_storage/{external_storage_id}` | `Getanexternalstorageconfiguration` | Get an external storage configuration | - | admin key |
| DELETE | `/organization/external_storage/{external_storage_id}` | `Deleteanexternalstorageconfiguration` | Delete an external storage configuration | - | admin key |
| POST | `/organization/external_storage/{external_storage_id}/validate` | `Validateanexternalstorageconfiguration` | Validate an external storage configuration | - | admin key |
| GET | `/organization/spend_limit` | `Getorganizationspendlimit` | Get organization spend limit | - | admin key |
| POST | `/organization/spend_limit` | `Updateorganizationspendlimit` | Update organization spend limit | application/json | admin key |
| DELETE | `/organization/spend_limit` | `Deleteorganizationspendlimit` | Delete organization spend limit | - | admin key |
| GET | `/organization/projects/{project_id}/spend_limit` | `Getprojectspendlimit` | Get project spend limit | - | admin key |
| DELETE | `/organization/projects/{project_id}/spend_limit` | `Deleteprojectspendlimit` | Delete project spend limit | - | admin key |
| POST | `/organization/projects/{project_id}/spend_limit` | `Updateprojectspendlimit` | Update project spend limit | application/json | admin key |
| GET | `/organization/api_key_expiry_policy` | `GetOrganizationApiKeyExpiryPolicy` | Retrieve organization API key expiry policy | - | admin key |
| GET | `/organization/projects/{project_id}/api_key_expiry_policy` | `GetProjectApiKeyExpiryPolicy` | Retrieve project API key expiry policy | - | admin key |
| GET | `/organization/projects/{project_id}/service_tier_settings` | `Retrieveprojectservicetiersettings` | Retrieve project service tier settings | - | admin key |
| POST | `/organization/projects/{project_id}/service_tier_settings` | `Updateprojectservicetiersettings` | Update project service tier settings | application/json | admin key |
| POST | `/organization/projects/{project_id}/service_accounts/{service_account_id}/api_keys` | `CreateanAPIkeyforaserviceaccount` | Create an API key for a service account | application/json | admin key |
| GET | `/organization/health/alerts/{alert_id}` | `Retrieveahealthalert` | Retrieve a health alert | - | admin key |
| POST | `/organization/health/alert_rules` | `Createahealthalertrule` | Create a health alert rule | application/json | admin key |
| GET | `/organization/health/alert_rules` | `Listhealthalertrules` | List health alert rules | - | admin key |
| GET | `/organization/health/alert_rules/{alert_rule_id}` | `Retrieveahealthalertrule` | Retrieve a health alert rule | - | admin key |
| POST | `/organization/health/alert_rules/{alert_rule_id}` | `Updateahealthalertrule` | Update a health alert rule | application/json | admin key |
| DELETE | `/organization/health/alert_rules/{alert_rule_id}` | `Deleteahealthalertrule` | Delete a health alert rule | - | admin key |
| GET | `/organization/projects/{project_id}/health/alerts/{alert_id}` | `Retrieveaprojecthealthalert` | Retrieve a project health alert | - | admin key |
| POST | `/organization/projects/{project_id}/health/alert_rules` | `Createaprojecthealthalertrule` | Create a project health alert rule | application/json | admin key |
| GET | `/organization/projects/{project_id}/health/alert_rules` | `Listprojecthealthalertrules` | List project health alert rules | - | admin key |
| GET | `/organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` | `Retrieveaprojecthealthalertrule` | Retrieve a project health alert rule | - | admin key |
| POST | `/organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` | `Updateaprojecthealthalertrule` | Update a project health alert rule | application/json | admin key |
| DELETE | `/organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` | `Deleteaprojecthealthalertrule` | Delete a project health alert rule | - | admin key |
| GET | `/organization/webhook_endpoints` | `ListOrganizationWebhookEndpoints` | List Organization Webhook Endpoints | - | admin key |
| POST | `/organization/webhook_endpoints` | `CreateOrganizationWebhookEndpoint` | Create Organization Webhook Endpoint | application/json | admin key |
| GET | `/organization/webhook_endpoints/{webhook_endpoint_id}` | `RetrieveOrganizationWebhookEndpoint` | Retrieve Organization Webhook Endpoint | - | admin key |
| POST | `/organization/webhook_endpoints/{webhook_endpoint_id}` | `UpdateOrganizationWebhookEndpoint` | Update Organization Webhook Endpoint | application/json | admin key |
| DELETE | `/organization/webhook_endpoints/{webhook_endpoint_id}` | `DeleteOrganizationWebhookEndpoint` | Delete Organization Webhook Endpoint | - | admin key |
| POST | `/organization/webhook_endpoints/{webhook_endpoint_id}/rotate_secret` | `RotateOrganizationWebhookEndpointSigningSecret` | Rotate Organization Webhook Endpoint Signing Secret | application/json | admin key |
| POST | `/organization/webhook_endpoints/{webhook_endpoint_id}/test` | `TestOrganizationWebhookEndpoint` | Test Organization Webhook Endpoint | application/json | admin key |
| GET | `/organization/webhook_event_types` | `ListOrganizationWebhookEventTypes` | List Organization Webhook Event Types | - | admin key |

## projects

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/projects/{project_id}/groups/{group_id}/roles` | `list-project-group-role-assignments` | List project group role assignments | - | admin key |
| POST | `/projects/{project_id}/groups/{group_id}/roles` | `assign-project-group-role` | Assign project role to group | application/json | admin key |
| GET | `/projects/{project_id}/groups/{group_id}/roles/{role_id}` | `retrieve-project-group-role` | Retrieve project group role | - | admin key |
| DELETE | `/projects/{project_id}/groups/{group_id}/roles/{role_id}` | `unassign-project-group-role` | Unassign project role from group | - | admin key |
| GET | `/projects/{project_id}/roles` | `list-project-roles` | List project roles | - | admin key |
| POST | `/projects/{project_id}/roles` | `create-project-role` | Create project role | application/json | admin key |
| GET | `/projects/{project_id}/roles/{role_id}` | `retrieve-project-role` | Retrieve project role | - | admin key |
| POST | `/projects/{project_id}/roles/{role_id}` | `update-project-role` | Update project role | application/json | admin key |
| DELETE | `/projects/{project_id}/roles/{role_id}` | `delete-project-role` | Delete project role | - | admin key |
| GET | `/projects/{project_id}/users/{user_id}/roles` | `list-project-user-role-assignments` | List project user role assignments | - | admin key |
| POST | `/projects/{project_id}/users/{user_id}/roles` | `assign-project-user-role` | Assign project role to user | application/json | admin key |
| GET | `/projects/{project_id}/users/{user_id}/roles/{role_id}` | `retrieve-project-user-role` | Retrieve project user role | - | admin key |
| DELETE | `/projects/{project_id}/users/{user_id}/roles/{role_id}` | `unassign-project-user-role` | Unassign project role from user | - | admin key |

## safety

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| GET | `/safety/cases/{id}` | `Getsafetycase` | Get safety case | - | - |
| GET | `/safety/alerts/{id}` | `Getprojectsafetyalert` | Get project safety alert | - | - |

## decisions

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/decisions` | `createDecision` | Create a decision | application/json | - |

## content_provenance_checks

| Method | Path | Operation | Summary | Request body | Flags |
|---|---|---|---|---|---|
| POST | `/content_provenance_checks` | `Createcontentprovenancecheck` | Create content provenance check | multipart/form-data | multipart |

## Responses beta variants (?beta=true)

| Method | Spec path key | Operation | Flags |
|---|---|---|---|
| POST | `/responses?beta=true` | `beta_createResponse` | SSE, hdr openai-beta |
| GET | `/responses/{response_id}?beta=true` | `beta_getResponse` | SSE, hdr openai-beta |
| DELETE | `/responses/{response_id}?beta=true` | `beta_deleteResponse` | hdr openai-beta |
| POST | `/responses/{response_id}/cancel?beta=true` | `beta_cancelResponse` | hdr openai-beta |
| POST | `/responses/compact?beta=true` | `beta_Compactconversation` | hdr openai-beta |
| GET | `/responses/{response_id}/input_items?beta=true` | `beta_listInputItems` | hdr openai-beta |
| POST | `/responses/input_tokens?beta=true` | `beta_Getinputtokencounts` | hdr openai-beta |

## Webhook events (spec `webhooks` section)

Delivered by POST to subscriber endpoints; verify with the `webhook-id`, `webhook-timestamp` and `webhook-signature` headers (Standard Webhooks scheme).

- `agent_environment_expired`
- `agent_environment_failed`
- `agent_environment_ready`
- `agent_environment_suspended`
- `agent_session_action_required`
- `agent_session_async_action_requested`
- `agent_session_created`
- `agent_session_failed`
- `agent_session_idle`
- `agent_session_in_progress`
- `batch_cancelled`
- `batch_completed`
- `batch_expired`
- `batch_failed`
- `eval_run_canceled`
- `eval_run_failed`
- `eval_run_succeeded`
- `fine_tuning_job_cancelled`
- `fine_tuning_job_failed`
- `fine_tuning_job_succeeded`
- `health_alert_resolved`
- `health_alert_triggered`
- `live_call_incoming`
- `live_transport_connected`
- `live_transport_incoming`
- `realtime_call_incoming`
- `response_cancelled`
- `response_completed`
- `response_failed`
- `response_incomplete`
- `safety_alert_created`
- `safety_deactivation_issued`
- `safety_org_alert_created`
- `safety_warning_issued`

## Deprecated / retired (out of scope)

| Method | Path | Operation |
|---|---|---|
| GET | `/assistants` | `listAssistants` |
| POST | `/assistants` | `createAssistant` |
| GET | `/assistants/{assistant_id}` | `getAssistant` |
| POST | `/assistants/{assistant_id}` | `modifyAssistant` |
| DELETE | `/assistants/{assistant_id}` | `deleteAssistant` |
| POST | `/audio/translations` | `createTranslation` |
| POST | `/completions` | `createCompletion` |
| GET | `/evals` | `listEvals` |
| POST | `/evals` | `createEval` |
| GET | `/evals/{eval_id}` | `getEval` |
| POST | `/evals/{eval_id}` | `updateEval` |
| DELETE | `/evals/{eval_id}` | `deleteEval` |
| GET | `/evals/{eval_id}/runs` | `getEvalRuns` |
| POST | `/evals/{eval_id}/runs` | `createEvalRun` |
| GET | `/evals/{eval_id}/runs/{run_id}` | `getEvalRun` |
| DELETE | `/evals/{eval_id}/runs/{run_id}` | `deleteEvalRun` |
| POST | `/evals/{eval_id}/runs/{run_id}/cancel` | `cancelEvalRun` |
| GET | `/evals/{eval_id}/runs/{run_id}/output_items` | `getEvalRunOutputItems` |
| GET | `/evals/{eval_id}/runs/{run_id}/output_items/{output_item_id}` | `getEvalRunOutputItem` |
| POST | `/fine_tuning/alpha/graders/run` | `runGrader` |
| POST | `/fine_tuning/alpha/graders/validate` | `validateGrader` |
| GET | `/fine_tuning/checkpoints/{fine_tuned_model_checkpoint}/permissions` | `listFineTuningCheckpointPermissions` |
| POST | `/fine_tuning/checkpoints/{fine_tuned_model_checkpoint}/permissions` | `createFineTuningCheckpointPermission` |
| DELETE | `/fine_tuning/checkpoints/{fine_tuned_model_checkpoint}/permissions/{permission_id}` | `deleteFineTuningCheckpointPermission` |
| POST | `/fine_tuning/jobs` | `createFineTuningJob` |
| GET | `/fine_tuning/jobs` | `listPaginatedFineTuningJobs` |
| GET | `/fine_tuning/jobs/{fine_tuning_job_id}` | `retrieveFineTuningJob` |
| POST | `/fine_tuning/jobs/{fine_tuning_job_id}/cancel` | `cancelFineTuningJob` |
| GET | `/fine_tuning/jobs/{fine_tuning_job_id}/checkpoints` | `listFineTuningJobCheckpoints` |
| GET | `/fine_tuning/jobs/{fine_tuning_job_id}/events` | `listFineTuningEvents` |
| POST | `/fine_tuning/jobs/{fine_tuning_job_id}/pause` | `pauseFineTuningJob` |
| POST | `/fine_tuning/jobs/{fine_tuning_job_id}/resume` | `resumeFineTuningJob` |
| POST | `/images/variations` | `createImageVariation` |
| POST | `/threads` | `createThread` |
| POST | `/threads/runs` | `createThreadAndRun` |
| GET | `/threads/{thread_id}` | `getThread` |
| POST | `/threads/{thread_id}` | `modifyThread` |
| DELETE | `/threads/{thread_id}` | `deleteThread` |
| GET | `/threads/{thread_id}/messages` | `listMessages` |
| POST | `/threads/{thread_id}/messages` | `createMessage` |
| GET | `/threads/{thread_id}/messages/{message_id}` | `getMessage` |
| POST | `/threads/{thread_id}/messages/{message_id}` | `modifyMessage` |
| DELETE | `/threads/{thread_id}/messages/{message_id}` | `deleteMessage` |
| GET | `/threads/{thread_id}/runs` | `listRuns` |
| POST | `/threads/{thread_id}/runs` | `createRun` |
| GET | `/threads/{thread_id}/runs/{run_id}` | `getRun` |
| POST | `/threads/{thread_id}/runs/{run_id}` | `modifyRun` |
| POST | `/threads/{thread_id}/runs/{run_id}/cancel` | `cancelRun` |
| GET | `/threads/{thread_id}/runs/{run_id}/steps` | `listRunSteps` |
| GET | `/threads/{thread_id}/runs/{run_id}/steps/{step_id}` | `getRunStep` |
| POST | `/threads/{thread_id}/runs/{run_id}/submit_tool_outputs` | `submitToolOuputsToRun` |
| POST | `/videos` | `createVideo` |
| GET | `/videos` | `ListVideos` |
| POST | `/videos/characters` | `CreateVideoCharacter` |
| GET | `/videos/characters/{character_id}` | `GetVideoCharacter` |
| POST | `/videos/edits` | `CreateVideoEdit` |
| POST | `/videos/extensions` | `CreateVideoExtend` |
| GET | `/videos/{video_id}` | `GetVideo` |
| DELETE | `/videos/{video_id}` | `DeleteVideo` |
| GET | `/videos/{video_id}/content` | `RetrieveVideoContent` |
| POST | `/videos/{video_id}/remix` | `CreateVideoRemix` |
