#pragma once

#ifdef __cplusplus
extern "C" {
#endif  // __cplusplus

struct task;

void task_queue_init(void);
void task_queue_tick(void);

/// For tasks that are periodic.
struct task* task_queue_register_periodic(void (*entry)(void*), void* ctx,
                                          unsigned int millisec);

void task_queue_register_oneshot(void (*entry)(void*), void* ctx,
                                 unsigned int millisec);

// For tasks that are not periodic but are used repeatedly.  The application
// should call the register function at the start.  It makes the library
// allocate the resource.  Then the application should call the schedule
// function to make the task run later.  If the task is already scheduled to
// run, the old schedule is cancelled.  The is_scheduled function returns true
// once the schedule function is called.  Then it returns false after the task
// runs.
struct task* task_queue_register_non_periodic(void (*entry)(void*), void* ctx);
void task_queue_schedule_non_periodic(struct task* handle, unsigned millisec);
bool task_queue_is_scheduled(const struct task* handle);

#ifdef __cplusplus
}
#endif  // __cplusplus
