package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.exception.BadRequestException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class FileStorageService {

    public static final long MAX_FILE_BYTES = 5L * 1024 * 1024;
    private static final String MENU_URL_PREFIX = "/uploads/menu/";

    private static final Map<String, String> ALLOWED_EXTENSIONS = Map.of(
            "image/jpeg", ".jpg",
            "image/png", ".png",
            "image/webp", ".webp"
    );

    private final AppProperties props;

    public String storeMenuImage(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("Image file must not be empty.");
        }
        if (file.getSize() > MAX_FILE_BYTES) {
            throw new BadRequestException("File size must not exceed 5 MB.");
        }

        String contentType = file.getContentType();
        if (!StringUtils.hasText(contentType)) {
            throw new BadRequestException("Unsupported file type. Only JPEG, PNG, and WebP are allowed.");
        }
        String normalizedType = contentType.toLowerCase(Locale.ROOT).split(";")[0].trim();
        String extension = ALLOWED_EXTENSIONS.get(normalizedType);
        if (extension == null) {
            throw new BadRequestException("Unsupported file type: " + contentType
                    + ". Only image/jpeg, image/png, and image/webp are allowed.");
        }

        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException ex) {
            throw new BadRequestException("Could not read uploaded file.");
        }

        if (bytes.length > MAX_FILE_BYTES) {
            throw new BadRequestException("File size must not exceed 5 MB.");
        }
        if (!matchesMagicBytes(normalizedType, bytes)) {
            throw new BadRequestException("File content does not match the declared image format.");
        }

        Path menuDir = resolveMenuUploadDir();
        String filename = UUID.randomUUID() + extension;
        Path target = menuDir.resolve(filename).normalize();
        if (!target.startsWith(menuDir)) {
            throw new BadRequestException("Invalid file path.");
        }

        try {
            Files.createDirectories(menuDir);
            Files.write(target, bytes);
        } catch (IOException ex) {
            throw new IllegalStateException("Could not save image to disk: " + filename, ex);
        }

        return MENU_URL_PREFIX + filename;
    }

    public void deleteIfExists(String imageUrl) {
        if (!StringUtils.hasText(imageUrl) || !imageUrl.startsWith(MENU_URL_PREFIX)) {
            return;
        }
        String filename = imageUrl.substring(MENU_URL_PREFIX.length());
        if (filename.contains("/") || filename.contains("\\") || filename.contains("..")) {
            return;
        }
        Path menuDir = resolveMenuUploadDir();
        Path target = menuDir.resolve(filename).normalize();
        if (target.startsWith(menuDir)) {
            try {
                Files.deleteIfExists(target);
            } catch (IOException ex) {
                log.warn("Could not delete old menu image: {}", target, ex);
            }
        }
    }

    private Path resolveMenuUploadDir() {
        return Path.of(props.uploadDir(), "menu").toAbsolutePath().normalize();
    }

    private static boolean matchesMagicBytes(String mime, byte[] b) {
        return switch (mime) {
            case "image/jpeg" -> b.length >= 3
                    && (b[0] & 0xFF) == 0xFF
                    && (b[1] & 0xFF) == 0xD8
                    && (b[2] & 0xFF) == 0xFF;
            case "image/png" -> b.length >= 8
                    && (b[0] & 0xFF) == 0x89
                    && b[1] == 0x50
                    && b[2] == 0x4E
                    && b[3] == 0x47
                    && b[4] == 0x0D
                    && b[5] == 0x0A
                    && b[6] == 0x1A
                    && b[7] == 0x0A;
            case "image/webp" -> b.length >= 12
                    && b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F'
                    && b[8] == 'W' && b[9] == 'E' && b[10] == 'B' && b[11] == 'P';
            default -> false;
        };
    }
}
