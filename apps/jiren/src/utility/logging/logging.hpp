#pragma once

#include <cstdio>

#define LOG_COLOR_RESET "\033[0m"
#define LOG_COLOR_DEBUG "\033[90m" // Gray
#define LOG_COLOR_INFO "\033[36m"  // Cyan
#define LOG_COLOR_WARN "\033[33m"  // Yellow
#define LOG_COLOR_ERROR "\033[31m" // Red
#define LOG_COLOR_FATAL "\033[35m" // Magenta

// Internal macro formatter
#define LOG_IMPL(level, color, stream, fmt, ...)                               \
  std::fprintf(stream, "%s[%s] " LOG_COLOR_RESET "%s:%d: " fmt "%s\n", color,  \
               level, __FILE__, __LINE__, ##__VA_ARGS__, LOG_COLOR_RESET)

#define LOG_DEBUG(fmt, ...)                                                    \
  LOG_IMPL("DEBUG", LOG_COLOR_DEBUG, stdout, fmt, ##__VA_ARGS__)
#define LOG_INFO(fmt, ...)                                                     \
  LOG_IMPL("INFO", LOG_COLOR_INFO, stdout, fmt, ##__VA_ARGS__)
#define LOG_WARN(fmt, ...)                                                     \
  LOG_IMPL("WARN", LOG_COLOR_WARN, stderr, fmt, ##__VA_ARGS__)
#define LOG_ERROR(fmt, ...)                                                    \
  LOG_IMPL("ERROR", LOG_COLOR_ERROR, stderr, fmt, ##__VA_ARGS__)
#define LOG_FATAL(fmt, ...)                                                    \
  LOG_IMPL("FATAL", LOG_COLOR_FATAL, stderr, fmt, ##__VA_ARGS__)
