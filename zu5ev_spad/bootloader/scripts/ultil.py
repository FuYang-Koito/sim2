import time
import functools

def allow_call_retry(max_retries=3, delay=0.2):
    """
    decorator to allow failure retry for wrapped function
    @param c  max retries
    @param w  delay btw. consecutive calls
    @return boolean
    """
    assert max_retries > 0

    def decorator(func):
        @functools.wraps(func)
        def wrapper(*args, **kwargs):
            ok = False

            for _ in range(max_retries):
                ok = func(*args, **kwargs)

                if ok:
                    break

                time.sleep(delay)

            return ok

        return wrapper

    return decorator