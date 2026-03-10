FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY build/libs/notification-service-*.jar app.jar
# V1: container — Spring Boot embedded server
# V2: Lambda uses the shadow JAR (*-aws.jar) uploaded directly to Lambda; this image is V1 only
ENTRYPOINT ["java", "-jar", "app.jar"]
