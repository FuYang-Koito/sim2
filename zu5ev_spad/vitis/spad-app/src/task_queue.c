#include <peripheral.h>
#include <task_queue.h>

#include "list.h"

#define TASK_QUEUE_COUNTER_PER_MILISEC(mil) \
  ((mil) / (1000 / SYSTEM_TICK_FREQUENCY))

#define TASK_QUEUE_MAX_COUNT (16)

#define TASK_FLAG_ONESHOT (0x01)

struct task {
  void (*entry)(void*);
  void* param;

  unsigned int flags;
  // 0 means that the task is not periodic and that it is not to be run until
  // scheduled again.
  unsigned tick_countdown;
  // 0 means that the task is not periodic.
  unsigned tick_reload;

  struct list_head list;
};

static struct task block_pool[TASK_QUEUE_MAX_COUNT];
static struct list_head task_block_free_list;
static struct list_head task_block_ready_list;

void task_queue_init(void)
{
  INIT_LIST_HEAD(&task_block_free_list);
  INIT_LIST_HEAD(&task_block_ready_list);
  for (int i = 0; i < TASK_QUEUE_MAX_COUNT; ++i) {
    INIT_LIST_HEAD(&block_pool[i].list);
    list_add_tail(&block_pool[i].list, &task_block_free_list);
  }
}

void task_queue_tick(void) {
  struct list_head *lookahead;
  for (struct task* block =
           list_entry(task_block_ready_list.next, struct task, list);
       &block->list != &task_block_ready_list;
       block = list_entry(lookahead, struct task, list)) {
    lookahead = block->list.next;
    if (block->tick_countdown == 0U) continue;
    block->tick_countdown -= 1;
    if ((block->tick_countdown <= 0) && block->entry) {
      // Whatever the function changes should not get overwritten.  So the field
      // should be set before the function runs.
      block->tick_countdown = block->tick_reload;
      block->entry(block->param);

      if (block->flags & TASK_FLAG_ONESHOT) {
        list_move_tail(&block->list, &task_block_free_list);
      }
    }
  }
}

static struct task* task_queue_register_opt(void (*entry)(void*), void* ctx,
                                            unsigned int flags) {
  if (list_empty(&task_block_free_list)) {
    return NULL;
  }

  struct list_head *list = task_block_free_list.next;
  struct task* block = list_entry(list, struct task, list);
  block->entry = entry;
  block->param = ctx;
  block->flags = flags;
  block->tick_reload = 0U;
  block->tick_countdown = 0U;
  list_move_tail(list, &task_block_ready_list);
  return block;
}

struct task* task_queue_register_periodic(void (*entry)(void*), void* ctx,
                                          unsigned int millisec) {
  auto handle = task_queue_register_opt(entry, ctx, 0);
  task_queue_schedule_non_periodic(handle, millisec);
  handle->tick_reload = handle->tick_countdown;
  return handle;
}

void task_queue_register_oneshot(void (*entry)(void*), void* ctx,
                                 unsigned int millisec) {
  task_queue_schedule_non_periodic(
      task_queue_register_opt(entry, ctx, TASK_FLAG_ONESHOT), millisec);
}

struct task* task_queue_register_non_periodic(void (*entry)(void*), void* ctx) {
  return task_queue_register_opt(entry, ctx, 0U);
}

void task_queue_schedule_non_periodic(struct task* handle, unsigned millisec) {
  if (handle != nullptr)
    handle->tick_countdown = TASK_QUEUE_COUNTER_PER_MILISEC(millisec) ?: 1U;
}

bool task_queue_is_scheduled(const struct task* handle) {
  return handle != nullptr && handle->tick_countdown != 0u;
}
