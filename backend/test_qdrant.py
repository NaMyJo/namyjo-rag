from qdrant_client import QdrantClient

client = QdrantClient(path="./qdrant_db")

print("Qdrant 정상 실행")

client.close()