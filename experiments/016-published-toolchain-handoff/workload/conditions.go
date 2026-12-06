package main

import "runtimeconditions.io/x/rc/source"

// declaration states what this experiment workload needs. The calls do nothing
// when the app runs; the Runtime Conditions profiler reads them from source.
func declaration() {
	_ = source.RcSourceControl(
		source.Git{
			Access: source.Access{
				source.AccessItemFetch,
				source.AccessItemPull,
				source.AccessItemPush,
			},
			Provider: source.ProviderGithub,
		},
	)
}
