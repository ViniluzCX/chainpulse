// Package model holds the types returned by the API.
package model

import (
	"strings"
	"time"
)

// Transfer is an indexed Transfer event.
type Transfer struct {
	TxHash      string `json:"tx_hash"`
	BlockNumber int64  `json:"block_number"`
	LogIndex    int32  `json:"log_index"`
	FromAddress string `json:"from_address"`
	ToAddress   string `json:"to_address"`
	// Value is a uint256 kept as a decimal string: JSON numbers lose precision.
	Value     string    `json:"value"`
	Timestamp time.Time `json:"timestamp"`
}

// Balance is the balance of an address, computed from its transfers.
type Balance struct {
	Address string `json:"address"`
	Balance string `json:"balance"`
	// BlockNumber is the last indexed block, or null before the first one.
	BlockNumber *int64 `json:"block_number"`
}

// Stats summarizes the indexed data.
type Stats struct {
	TotalTransfers  int64  `json:"total_transfers"`
	LastBlock       *int64 `json:"last_block"`
	UniqueAddresses int64  `json:"unique_addresses"`
}

// Pagination describes the page returned by a list endpoint.
type Pagination struct {
	Page    int   `json:"page"`
	PerPage int   `json:"per_page"`
	Total   int64 `json:"total"`
}

// Offset is the number of rows before the page.
func (p Pagination) Offset() int64 {
	return int64(p.Page-1) * int64(p.PerPage)
}

// Page is the response of a list endpoint.
type Page[T any] struct {
	Data       []T        `json:"data"`
	Pagination Pagination `json:"pagination"`
}

// ParseAddress validates an Ethereum address and returns it in lowercase, which
// is how the indexer stores addresses.
func ParseAddress(s string) (string, bool) {
	if len(s) != 42 || !strings.HasPrefix(s, "0x") {
		return "", false
	}

	s = strings.ToLower(s)
	for _, c := range s[2:] {
		if (c < '0' || c > '9') && (c < 'a' || c > 'f') {
			return "", false
		}
	}

	return s, true
}
