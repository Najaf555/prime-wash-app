import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'edit_package_view.dart';

class ManagePackagesView extends StatefulWidget {
  const ManagePackagesView({super.key});

  @override
  State<ManagePackagesView> createState() => _ManagePackagesViewState();
}

class _ManagePackagesViewState extends State<ManagePackagesView> {
  bool _isLoading = false;

  Future<void> _deletePackage(String packageId, String packageName) async {
    // Show confirmation dialog
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete Package'),
          content: Text('Are you sure you want to delete "$packageName"? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await FirebaseFirestore.instance.collection('packages').doc(packageId).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Package deleted successfully!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete package: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Manage Packages', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp, color: Colors.white)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF16726),
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Color(0xFFF16726)))
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('packages').orderBy('createdAt', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator(color: Color(0xFFF16726)));
                }
                
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 64.w, color: Colors.red),
                        SizedBox(height: 16.h),
                        Text('Error loading packages', style: TextStyle(fontSize: 16.sp, color: Colors.red)),
                        SizedBox(height: 8.h),
                        Text(snapshot.error.toString(), style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                      ],
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                
                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined, size: 64.w, color: Colors.grey),
                        SizedBox(height: 16.h),
                        Text('No packages found', style: TextStyle(fontSize: 18.sp, color: Colors.grey)),
                        SizedBox(height: 8.h),
                        Text('Add some packages to get started', style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade500)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.all(16.w),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>?;
                    final name = data?['name'] ?? 'Unknown Package';
                    final price = data?['price']?.toString() ?? '0.0';
                    final desc = data?['description'] ?? 'No description';
                    final features = List<String>.from(data?['features'] ?? []);
                    final createdAt = data?['createdAt'] as Timestamp?;
                    
                    return Card(
                      margin: EdgeInsets.only(bottom: 16.h),
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      child: Padding(
                        padding: EdgeInsets.all(16.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: TextStyle(
                                          fontSize: 18.sp,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFF16726),
                                        ),
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        '\$$price',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: Icon(Icons.more_vert, color: Color(0xFFF16726)),
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => EditPackageView(packageId: doc.id, packageData: data),
                                        ),
                                      );
                                    } else if (value == 'delete') {
                                      _deletePackage(doc.id, name);
                                    }
                                  },
                                  itemBuilder: (BuildContext context) => [
                                    PopupMenuItem<String>(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit, color: Color(0xFFF16726)),
                                          SizedBox(width: 8.w),
                                          Text('Edit'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete, color: Colors.red),
                                          SizedBox(width: 8.w),
                                          Text('Delete', style: TextStyle(color: Colors.red)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              desc,
                              style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade600),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (features.isNotEmpty) ...[
                              SizedBox(height: 12.h),
                              Text(
                                'Features:',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: Colors.black87),
                              ),
                              SizedBox(height: 4.h),
                              Wrap(
                                spacing: 8.w,
                                runSpacing: 4.h,
                                children: features.take(3).map((feature) => Chip(
                                  label: Text(
                                    feature,
                                    style: TextStyle(fontSize: 12.sp),
                                  ),
                                  backgroundColor: Color(0xFFF16726).withValues(alpha: 0.1),
                                  side: BorderSide(color: Color(0xFFF16726).withValues(alpha: 0.3)),
                                )).toList(),
                              ),
                              if (features.length > 3)
                                Padding(
                                  padding: EdgeInsets.only(top: 4.h),
                                  child: Text(
                                    '+${features.length - 3} more features',
                                    style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade500),
                                  ),
                                ),
                            ],
                            if (createdAt != null) ...[
                              SizedBox(height: 12.h),
                              Text(
                                'Created: ${createdAt.toDate().toString().split(' ')[0]}',
                                style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade500),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
} 