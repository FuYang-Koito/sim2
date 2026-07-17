import ipaddress
import itertools

import netifaces


def list_iff_addresses(prefix="0.0.0.0/0"):
    return {
        address.exploded
        for _ in itertools.chain.from_iterable(
            netifaces.ifaddresses(interface).get(netifaces.AF_INET, [])
            for interface in netifaces.interfaces()
        )
        if (address := ipaddress.IPv4Address(_["addr"]))
        in ipaddress.IPv4Network(prefix)
    }
